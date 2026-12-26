import argparse
from collections.abc import Callable, Mapping
from typing import TYPE_CHECKING, Protocol
import contextlib
import json
import os
from pathlib import Path
from graph_api import load_graph
import shutil
import subprocess
import sys
import tempfile
import time

from smoke_mpv import write_video
from smoke_plugins import check_intermediate


if TYPE_CHECKING:
    from session import MpvClient


class Player(Protocol):
    def get(self, name: str, default: object = None) -> object: ...


def text_field(record: Mapping[str, object], key: str) -> str:
    value = record[key]
    if not isinstance(value, str):
        raise ValueError(f"Expected string field {key}")
    return value


def bundle_resources(app: Path) -> Path:
    app = Path(app).resolve()
    resources = app / "Contents" / "Resources"
    if app.suffix != ".app" or not (resources / "player" / "application.py").is_file():
        raise ValueError("Choose the extracted application bundle")
    return resources


def make_fixtures(directory: Path) -> tuple[list[Path], Path]:
    configuration = directory / "mpv configuration"
    configuration.mkdir()
    (configuration / "mpv.conf").write_text(
        "vo=null\nao=null\nforce-window=no\nmacos-app-activation-policy=prohibited\n"
        "loop-file=inf\nload-scripts=no\nytdl=no\n"
    )
    files = [directory / name for name in ("first motion.y4m", "second ü motion.y4m", "third motion.y4m")]
    for file in files:
        write_video(file)
    return files, configuration


def wait_for[T](check: Callable[[], T | None], message: str, timeout: int = 12) -> T:
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        value = check()
        if value:
            return value
        time.sleep(0.05)
    raise AssertionError(message)


def alive(pid: int) -> bool:
    try:
        os.kill(pid, 0)
        return True
    except ProcessLookupError:
        return False


def backend_response(resources: Path, state: Path, command: str, request: Mapping[str, object] | None,
                     environment: Mapping[str, str] | None) -> tuple[subprocess.CompletedProcess[str], dict[str, object]]:
    from session import require_object

    payload: Mapping[str, object] = {} if request is None else request
    result = subprocess.run([sys.executable, "-B", str(resources / "player" / "application.py"), command, "--state-dir", str(state), "--bundle-root", str(resources)], input=json.dumps(payload), capture_output=True, text=True, env=environment, timeout=45)
    try:
        response: object = json.loads(result.stdout)
        value = require_object(response)
    except ValueError as error:
        raise AssertionError("The application backend returned invalid JSON: " + result.stderr[-4096:]) from error
    return result, value


def backend(resources: Path, state: Path, command: str, request: Mapping[str, object] | None = None,
            environment: Mapping[str, str] | None = None) -> dict[str, object]:
    result, value = backend_response(resources, state, command, request, environment)
    if result.returncode or not value.get("ok"):
        raise AssertionError("The application backend failed: " + json.dumps(value) + result.stderr[-4096:])
    return value


def intermediate_pixels(resources: Path) -> None:
    import vapoursynth as vs
    from fractions import Fraction
    graph = load_graph(resources / "player" / "graph.vpy")
    core = vs.core
    source = core.std.BlankClip(width=320, height=192, format=vs.YUV420P8, length=4, fpsnum=24, fpsden=1, color=[32, 128, 128])
    def moving_bar(n: int, f: vs.VideoFrame) -> vs.VideoFrame:
        output = f.copy()
        pixels = output[0]
        for y in range(output.height):
            for x in range(output.width):
                pixels[y, x] = (180 if 64 + n * 4 <= x < 112 + n * 4 else 32) + n
        return output
    source = core.std.ModifyFrame(source, clips=source, selector=moving_bar)
    output = graph.interpolate(source, graph.policy.DEFAULT_SETTINGS, Fraction(24), Fraction(48), resources.parent / "Frameworks", gpu=False)
    assert output.fps == Fraction(48)
    with source.get_frame(0) as previous, source.get_frame(1) as following, output.get_frame(1) as generated:
        metrics = check_intermediate(bytes(previous[0]), bytes(following[0]), bytes(generated[0]))
    print("PASS: extracted application plugins generated a motion-compensated intermediate: " + str(metrics), flush=True)


def client_for(state: Path) -> tuple[dict[str, object], MpvClient]:
    import session
    record = session.read_json(state / "session.json")
    return record, session.MpvClient(Path(text_field(record, "socket")).parent / "mpv.sock")


def playlist(client: Player) -> list[str]:
    from session import require_array, require_object

    entries = require_array(client.get("playlist", []))
    return [text_field(require_object(entry), "filename") for entry in entries]


def filter_payload(value: object) -> str:
    from session import require_array, require_object

    for item in require_array(value):
        entry = require_object(item)
        if entry.get("label") == "svp-interpolate":
            return text_field(require_object(entry["params"]), "user-data")
    raise AssertionError("Interpolation filter not found")


def lua_playback_contract(resources: Path, directory: Path, files: list[Path]) -> None:
    from settings_api import INTERPOLATION_DEFAULTS

    scratch = directory / "lua playback probe"
    scratch.mkdir()
    subtitle = scratch / "caption.srt"
    subtitle.touch()
    config = {
        "state": str(scratch), "runtime": str(scratch), "identity": "isolated-probe",
        "playlist": str(resources / "player/playlist.lua"),
        "quality": str(resources / "player/playback_quality.lua"), "module": str(resources / "player/playback.lua"),
        "graph": str(resources / "player/graph.vpy"), "plugins": str(resources.parent / "Frameworks"),
        "normalizer": "fixture", "defaults": INTERPOLATION_DEFAULTS,
        "first": str(files[0]), "second": str(files[1]), "subtitle": str(subtitle),
    }
    subprocess.run([
        "mpv", "--no-config", "--load-scripts=no", "--vo=null", "--ao=null", "--force-window=no", "--idle=yes",
        "--macos-app-activation-policy=prohibited",
        "--script=" + str(Path(__file__).with_name("smoke_playback.lua")),
    ], env=dict(os.environ, OPEN_SVPFLOW_TEST_PLAYBACK=json.dumps(config)), check=True, timeout=10)
    print("PASS: Lua queue confirmation, subtitle drop, ask/cancel and rolling playback statistics", flush=True)


def same_media_path(actual: object, expected: Path) -> bool:
    if not isinstance(actual, str) or not actual:
        return False
    try:
        return expected.samefile(actual)
    except OSError:
        return False


def assert_playlist(client: Player, expected: list[Path]) -> None:
    actual = playlist(client)
    assert len(actual) == len(expected) and all(
        same_media_path(path, reference) for path, reference in zip(actual, expected)
    ), (actual, expected)


def stop_session(state: Path, record: dict[str, object] | None, client: MpvClient | None) -> None:
    if record is None and (state / "session.json").exists():
        with contextlib.suppress(OSError, ValueError, RuntimeError):
            record, client = client_for(state)
    if client is not None:
        with contextlib.suppress(OSError, RuntimeError, TimeoutError):
            client.command(["quit"], timeout=2)
        client.close()
    if record is not None:
        wait_for(lambda: not (state / "session.json").exists(), "Session rendezvous was not cleaned", timeout=25 if client is None else 8)
        wait_for(lambda: not Path(text_field(record, "socket")).parent.exists(), "Session temporary resources were not cleaned", timeout=8)


def headless_session(resources: Path, directory: Path, files: list[Path], environment: dict[str, str]) -> None:
    from policy import decode_payload
    from session import read_json, require_object
    from settings_api import normalize_document

    state = directory / "headless state"
    state.mkdir(mode=0o700)
    document = normalize_document(backend(resources, state, "settings-get", environment=environment)["document"])
    document["interpolation"]["backend"] = "cpu"
    document["playback"]["rate"] = "fixed"
    document["playback"]["fps"] = "48"
    backend(resources, state, "settings-save", {"document": document}, environment)
    record = client = None
    try:
        result = backend(resources, state, "open", {"files": [str(path) for path in files[:2]]}, environment)
        assert result["status"] == "started" and result["after_start"] == "quit_app", result
        record, client = client_for(state)
        player_pid = client.get("pid")
        assert isinstance(player_pid, int) and player_pid > 0
        assert record["pid"] == player_pid, "The playback session still requires a separate resident process"
        assert alive(player_pid)
        assert backend(resources, state, "status", environment=environment)["status"] == "started"
        assert read_json(state / "session.json")["pid"] == player_pid
        assert client.get("pid") == player_pid
        assert_playlist(client, files[:2])
        def playback_status() -> dict[str, object]:
            return require_object(backend(resources, state, "status", environment=environment).get("playback", {}))
        status = wait_for(
            lambda: (value if (value := playback_status()).get("interpolation") is True and value.get("target_fps") == 48 else None),
            "mpv did not report active interpolation at the configured target",
        )
        assert status["title"] == files[0].name, status
        client.command(["set_property", "pause", True])
        wait_for(lambda: playback_status().get("paused") is True, "mpv did not report paused playback")
        before_filters = client.get("vf")
        document["playback"]["fps"] = "72"
        document["preferences"]["new_files"] = "ask"
        for stage in ("super", "analyse", "smooth"):
            document["interpolation"]["native"][stage]["fast"] = 1
        document["interpolation"]["native"]["analyse"]["exact"] = False
        backend(resources, state, "settings-save", {"document": document}, environment)
        assert client.get("vf") == before_filters, "Settings changed the current movie graph"
        assert playback_status().get("target_fps") == 48, "Settings changed the current target in the playback status"
        requested = backend(resources, state, "open", {"files": [str(files[2])]}, environment)
        assert requested["status"] == "ask"
        assert_playlist(client, files[:2])
        question = text_field(requested, "ask_id")
        cancellation, rejected = backend_response(resources, state, "open", {"action": "cancel"}, environment)
        assert cancellation.returncode == 1 and rejected.get("ok") is False
        assert rejected.get("message") == "Invalid playback question"
        assert backend(resources, state, "status", environment=environment)["ask_id"] == question
        assert_playlist(client, files[:2])
        for action in ("append", "replace"):
            stale = backend(resources, state, "open", {"files": [str(files[2])], "action": action}, environment)
            assert stale.get("stale_ask") is True and stale.get("ask_id") == question
            assert_playlist(client, files[:2])
        cancelled = backend(resources, state, "open", {"action": "cancel", "ask_id": question}, environment)
        assert cancelled["status"] == "queued" and "ask_id" not in cancelled
        assert backend(resources, state, "status", environment=environment)["status"] == "started"
        assert_playlist(client, files[:2])
        backend(resources, state, "open", {"files": [str(files[2])], "action": "append"}, environment)
        assert_playlist(client, files)
        client.command(["set_property", "file-local-options/loop-file", "no"])
        client.command(["set_property", "pause", False])
        wait_for(
            lambda: same_media_path(client.get("path"), files[1]) and client.get("vf") != before_filters,
            "Playback did not advance to the next file with changed settings",
        )
        wait_for(lambda: playback_status().get("target_fps") == 72, "The next file's status did not report the new target")
        assert playback_status()["title"] == files[1].name
        assert client.get("pid") == player_pid
        previous = filter_payload(before_filters)
        current = filter_payload(client.get("vf"))
        assert decode_payload(previous)["settings"]["native"] == {"super": {}, "analyse": {}, "smooth": {}}
        assert decode_payload(current)["settings"]["native"] == {"super": {"fast": 1}, "analyse": {"fast": 1, "exact": False}, "smooth": {"fast": 1}}
        replaced = backend(resources, state, "open", {"files": [str(files[2])], "action": "replace"}, environment)
        assert replaced["status"] == "started"
        assert_playlist(client, files[2:])
        assert client.get("pid") == player_pid
        client.command(["set_property", "loop-file", "no"])
        wait_for(lambda: client.closed, "The player stayed running after the last file")
        print("PASS: first frames, one player, reconnect, ordered queue, ask/cancel/append/replace, current-file stability and next-file settings", flush=True)
    finally:
        stop_session(state, record, client)
    assert not (state / "playback.log").exists(), "Local playback created a persistent diagnostic log"
    assert backend(resources, state, "status", environment=environment)["status"] == "idle"
    print("PASS: owned session and temporary resources cleaned after mpv exit", flush=True)


def interpolation_failures(resources: Path, directory: Path, files: list[Path], environment: dict[str, str]) -> None:
    from session import read_json
    from settings_api import default_document, save_document

    state = directory / "failure state"
    settings = state / "settings.json"
    document = default_document()
    document["interpolation"]["backend"] = "cpu"
    document["playback"]["rate"] = "fixed"
    document["playback"]["fps"] = "48"
    save_document(settings, document)

    record = client = None
    try:
        assert backend(resources, state, "open", {"files": [str(file) for file in files[:2]]}, environment)["status"] == "started"
        record, client = client_for(state)
        document["playback"]["fps"] = "24"
        save_document(settings, document)
        client.command(["playlist-next", "force"])
        failed_client = client
        wait_for(lambda: failed_client.closed, "The session continued after failing to interpolate the next file")
        previous = read_json(state / ("event-" + text_field(record, "identity") + ".json"))
        assert previous["file_title"] == files[1].name, previous
        assert previous["rate_error"] and "must be higher" in text_field(previous, "message"), previous
    finally:
        stop_session(state, record, client)

    document["playback"]["fps"] = "48"
    save_document(settings, document)
    record = client = None
    try:
        opened = backend(resources, state, "open", {"files": [str(files[2])]}, environment)
        assert opened["status"] == "started" and opened.get("previous_failure") == previous, opened
        status = backend(resources, state, "status", environment=environment)
        assert status["status"] == "started" and "previous_failure" not in status, status
        record, client = client_for(state)
        client.command(["vf", "remove", "@svp-interpolate"])
        wait_for(lambda: client.closed, "The session continued after losing the interpolation filter")
        failure = read_json(state / ("event-" + text_field(record, "identity") + ".json"))
        assert failure["file_title"] == files[2].name, failure
        assert "filter failed or was disabled" in text_field(failure, "message"), failure
    finally:
        stop_session(state, record, client)
    print("PASS: incompatible next file and filter loss closed mpv, reported the reason, and allowed a fresh session", flush=True)


class Options(argparse.Namespace):
    package: Path


def main() -> None:
    parser = argparse.ArgumentParser(description="Bounded extracted-application integration acceptance")
    parser.add_argument("--package", type=Path, required=True)
    options = parser.parse_args(namespace=Options())
    resources = bundle_resources(options.package)
    sys.path.insert(0, str(resources / "player"))
    with tempfile.TemporaryDirectory(prefix="osvp-accept-") as temporary:
        directory = Path(temporary)
        inspection = backend(resources, directory / "dependency check", "check")
        assert inspection.get("ready"), inspection
        intermediate_pixels(resources)
        files, configuration = make_fixtures(directory)
        mirrored = directory / "user configuration" / "mpv"
        mirrored.mkdir(parents=True)
        sentinel = mirrored / "protected.txt"
        sentinel.write_text("A real mpv configuration must survive removal of its session link.")
        environment = dict(os.environ, MPV_HOME=str(configuration), XDG_CONFIG_HOME=str(mirrored.parent))
        headless = directory / "Resources"
        shutil.copytree(resources / "player", headless / "player")
        shutil.copytree(resources.parent / "Frameworks", directory / "Frameworks")
        lua_playback_contract(headless, directory, files)
        headless_session(headless, directory, files, environment)
        assert sentinel.is_file(), "Session shutdown followed the user's mpv configuration link"
        interpolation_failures(headless, directory, files, environment)


if __name__ == "__main__":
    main()
