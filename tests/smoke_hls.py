import argparse
import json
from fractions import Fraction
from pathlib import Path
import subprocess
import sys
import tempfile
import time
from urllib.request import urlopen

from smoke_mpv import write_video


def check_segment(data, rate):
    if len(data) < 188 or data[0] != 0x47:
        raise AssertionError("Expected an MPEG-TS segment")
    fields = "codec_name,width,height,color_space,color_transfer,color_primaries,r_frame_rate"
    result = subprocess.run(
        ["ffprobe", "-loglevel", "error", "-select_streams", "v:0", "-show_entries", "stream=" + fields,
         "-of", "json", "pipe:0"], input=data, capture_output=True, timeout=10, check=True,
    )
    video = json.loads(result.stdout)["streams"][0]
    expected = {"codec_name": "h264", "width": 320, "height": 192,
                "color_space": "bt709", "color_transfer": "bt709", "color_primaries": "bt709"}
    if not expected.items() <= video.items() or Fraction(video["r_frame_rate"]) != rate:
        raise AssertionError(video)


def encode(resources, directory, server):
    from dependencies import plugin_directory
    from launch import runtime_environment
    from settings_api import default_document
    from stream_process import producer_command, require_graph_output

    movie = directory / "fixture.y4m"
    write_video(movie)
    environment = runtime_environment(config_root=directory / "configuration")
    environment["OPEN_SVPFLOW_GRAPH_DIR"] = str(directory)
    document = default_document()
    profile = dict(document["stream"], width=320, height=192, output="hls", fps="48")
    command = producer_command(
        "mpv", resources, plugin_directory(resources), document, profile, directory / "play.sock",
        str(movie), None, "auto", "auto", [], attempt=1, upload_url=server.start("g1"),
    )
    command[1:1] = ["--macos-app-activation-policy=prohibited", "--force-window=no", "--load-scripts=no"]
    result = subprocess.run(command, capture_output=True, env=environment, timeout=45)
    if result.returncode:
        raise AssertionError((result.stdout + result.stderr)[-2048:])
    require_graph_output(directory / "graph-1.json", Fraction(48))
    deadline = time.monotonic() + 3
    while not server.playlist_status("g1")[1] and time.monotonic() < deadline:
        time.sleep(0.025)
    duration, complete = server.playlist_status("g1")
    if not complete or duration <= 0:
        raise AssertionError((duration, complete))
    _, playlist = server.publish("g1")
    with urlopen(playlist, timeout=2) as response:
        manifest = response.read().decode()
    segment = next(line for line in manifest.splitlines() if line.endswith(".ts"))
    with urlopen(playlist.rsplit("/", 1)[0] + "/" + segment, timeout=2) as response:
        check_segment(response.read(), Fraction(48))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--package", type=Path, required=True)
    resources = parser.parse_args().package.resolve()
    if resources.suffix == ".app":
        resources = resources / "Contents" / "Resources"
    sys.path.insert(0, str(resources / "player"))
    from media_server import MediaServer
    with tempfile.TemporaryDirectory() as folder:
        server = MediaServer("127.0.0.1", "127.0.0.1")
        try:
            encode(resources, Path(folder), server)
        finally:
            server.close()
    print("PASS: loopback HLS with VideoToolbox, H.264, 48 FPS and BT.709 color signaling")


if __name__ == "__main__":
    main()
