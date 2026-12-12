from contextlib import suppress
from fractions import Fraction
import hashlib
import json
import math
import os
from pathlib import Path
import shutil
import stat
import subprocess
import tempfile

from media_server import PLAYLIST_SEGMENTS
from policy import interpolation_filters
from session import MpvClient, read_json, stop_process
from settings_api import playback_settings


NANOSECONDS_PER_SECOND = 1_000_000_000


def watch_later_preferences(mpv, bundle_root, environment=None):
    script = bundle_root / "player/stream_resume_options.lua"
    command = [str(mpv), "--idle=yes", "--no-terminal", "--no-media-controls", "--load-scripts=no",
               "--load-auto-profiles=no", "--script=" + str(script)]
    try:
        result = subprocess.run(command, env=environment, stdin=subprocess.DEVNULL, capture_output=True,
                                timeout=3, check=True)
        preferences = json.loads(result.stdout)
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        raise RuntimeError("Could not read mpv watch-later settings.") from error
    if type(preferences) is not dict:
        raise RuntimeError("mpv returned invalid watch-later settings.")
    return preferences


def watch_later_arguments(preferences, position, audio, subtitle):
    resume = position is None and preferences.get("resume", True)
    arguments = ["--resume-playback=" + ("yes" if resume else "no"), "--save-position-on-quit=no"]
    if position is not None:
        arguments.append("--start=" + str(position))
    if preferences.get("directory"):
        arguments.append("--watch-later-dir=" + preferences["directory"])
    if type(preferences.get("options")) is list:
        arguments.append("--watch-later-options=" + ",".join(preferences["options"]))
    for key, option in (("check_mtime", "resume-playback-check-mtime"),
                        ("ignore_path", "ignore-path-in-watch-later-config"),
                        ("write_filename", "write-filename-in-watch-later-config")):
        if preferences.get(key):
            arguments.append("--" + option + "=yes")
    for option, track in (("aid", audio), ("sid", subtitle)):
        if not resume or track != "auto":
            arguments.append(f"--{option}={track}")
    return arguments


def watch_later_file(preferences, movie):
    directory = preferences.get("directory")
    if not directory:
        return None
    identity = Path(movie).name if preferences.get("ignore_path") and Path(movie).is_absolute() else movie
    filename = hashlib.md5(os.fsencode(identity), usedforsecurity=False).hexdigest().upper()
    return Path(directory) / filename


def prepare_watch_later(preferences, movie, directory):
    original = watch_later_file(preferences, movie)
    if preferences.get("resume", True) and original is not None and original.is_file() and not original.is_symlink():
        directory.mkdir()
        shutil.copy2(original, directory / original.name)
    return {**preferences, "directory": str(directory)}


def other_watch_later_options(filename, movie, movie_stat):
    if filename.is_symlink() or not filename.is_file():
        return b""
    headers = {os.fsencode("# " + name) for name in (movie, Path(movie).name)}
    with filename.open("rb") as stream:
        if movie_stat is not None:
            marker_time = os.fstat(stream.fileno()).st_mtime_ns // NANOSECONDS_PER_SECOND
            if marker_time != movie_stat.st_mtime_ns // NANOSECONDS_PER_SECOND:
                return b""
        return b"".join(line for line in stream
                        if line.partition(b"=")[0].strip() not in (b"start", b"aid", b"sid")
                        and line.rstrip(b"\r\n") not in headers)


def watch_later_snapshot(preferences, movie, filename):
    movie_stat = None
    path = Path(movie)
    if preferences.get("check_mtime") and path.is_absolute():
        try:
            movie_stat = path.stat()
        except OSError:
            return b"", None
        if not stat.S_ISREG(movie_stat.st_mode):
            return b"", None
    return other_watch_later_options(filename, movie, movie_stat), movie_stat


def write_watch_later(preferences, movie, position, audio, subtitle, *, complete=False):
    filename = watch_later_file(preferences, movie)
    if filename is None or not preferences.get("save"):
        return
    if complete:
        filename.unlink(missing_ok=True)
        return
    options = preferences.get("options") or ()
    lines = [f"start={position:.6f}"] if "start" in options else []
    for key, choice in (("aid", audio), ("sid", subtitle)):
        if key in options and (type(choice) is int or choice == "no"):
            lines.append(f"{key}={choice}")
    if preferences.get("write_filename") and Path(movie).is_absolute():
        name = Path(movie).name if preferences.get("ignore_path") else movie
        lines.insert(0, "# " + name)
    preserved, movie_stat = watch_later_snapshot(preferences, movie, filename)
    filename.parent.mkdir(parents=True, exist_ok=True)
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(mode="wb", dir=filename.parent, delete=False) as handle:
            temporary = Path(handle.name)
            handle.write("".join(line + "\n" for line in lines).encode("utf-8"))
            handle.write(preserved)
        if movie_stat is not None:
            os.utime(temporary, ns=(movie_stat.st_atime_ns, movie_stat.st_mtime_ns))
        os.replace(temporary, filename)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)


def producer_command(mpv, bundle_root, plugins, document, profile, socket_path, movie, position, audio, subtitle, subtitles, *,
                     attempt, upload_url, watch_later=None):
    width, height = profile["width"], profile["height"]
    rate = profile["fps"]
    filters = interpolation_filters(bundle_root / "player/graph.vpy", plugins, playback_settings(document),
                                    rate, attempt=attempt, stream_size=(width, height))
    filters += (f",lavfi=[scale=w=iw:h=ih:out_color_matrix=bt709:out_range=tv,format=pix_fmts=yuv420p,"
                f"pad={width}:{height}:(ow-iw)/2:(oh-ih)/2,setsar=1,fps={rate},"
                "setparams=range=tv:color_primaries=bt709:color_trc=bt709:colorspace=bt709]")
    fps = Fraction(rate)
    bitrate = profile["video_mbps"] * 1000000
    video_options = (f"b={bitrate},realtime=1,constant_bit_rate=1,profile=high,bf=0,g={round(fps)},"
                     f"time_base={1 / fps},colorspace=bt709,color_primaries=bt709,color_trc=bt709")
    return [
        str(mpv), "--no-config", "--no-media-controls", "--no-input-terminal", "--no-audio-display",
        "--hwdec=videotoolbox-copy", "--no-keep-open", "--no-ocopy-metadata",
        "--o=" + upload_url, "--of=hls", "--ovc=h264_videotoolbox", "--ovcopts=" + video_options,
        f"--ofopts=method=PUT,hls_time=1,hls_list_size={PLAYLIST_SEGMENTS},hls_segment_type=mpegts,hls_flags=independent_segments",
        "--oac=aac", "--oacopts=b=160000", "--audio-channels=stereo",
        "--audio-samplerate=48000", "--gapless-audio=yes", "--reset-on-next-file=aid,sid",
        "--hr-seek=yes", "--hr-seek-framedrop=no",
        "--input-ipc-server=" + str(socket_path), "--script=" + str(bundle_root / "player/stream_guard.lua"),
        "--vf=" + filters, *watch_later_arguments(watch_later or {}, position, audio, subtitle),
        *["--sub-file=" + path for path in subtitles], "--", movie,
    ]


def track_metadata(client, filename):
    try:
        start = float(client.get("options/start", 0))
    except (TypeError, ValueError):
        start = 0.0
    if not math.isfinite(start) or not 0 <= start <= 1e9:
        start = 0.0
    tracks = []
    for track in client.get("track-list", []):
        kind = track.get("type")
        if kind not in ("audio", "sub") or type(track.get("id")) is not int:
            continue
        label = " · ".join(str(track[key]) for key in ("lang", "title") if track.get(key))
        if not label and track.get("external-filename"):
            label = str(track["external-filename"]).rsplit("/", 1)[-1]
        tracks.append({"id": track["id"], "type": kind, "label": label, "selected": track.get("selected") is True})
    return {"tracks": tracks, "title": client.get("media-title", filename), "duration": client.get("duration", 0), "start": start}


def require_graph_output(report, rate):
    try:
        result = read_json(report)
    except (OSError, ValueError):
        result = {}
    if type(result.get("message")) is str:
        raise RuntimeError(result["message"])
    if result.get("target_fps") != float(rate):
        raise RuntimeError("The interpolation filter did not confirm a stream frame.")


class StreamPipeline:
    def __init__(self, argv, address, environment, profile, report):
        self.address = address
        self.report = report
        self.track_report = Path(address).with_suffix(".json")
        environment = dict(environment, OPEN_SVPFLOW_STREAM_TRACKS=str(self.track_report))
        self.rate = Fraction(profile["fps"])
        self.source = subprocess.Popen(argv, env=environment, stdin=subprocess.DEVNULL,
                                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self.client = None

    def player_properties(self):
        try:
            return read_json(self.track_report)
        except (OSError, ValueError):
            return self.connect_player()

    def connect_player(self):
        if self.client is not None and not self.client.closed:
            return self.client
        try:
            self.client = MpvClient(self.address, timeout=0.25)
        except OSError:
            self.client = None
        return self.client

    @property
    def exited(self):
        return self.source.poll() is not None

    @property
    def finished(self):
        return self.source.poll() == 0

    def close(self):
        if not self.exited and (client := self.connect_player()) is not None:
            with suppress(OSError, RuntimeError):
                client.command(["quit"], timeout=0.4)
            with suppress(subprocess.TimeoutExpired):
                self.source.wait(timeout=1)
        if self.client is not None:
            self.client.close()
        stop_process(self.source)
