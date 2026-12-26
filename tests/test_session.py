import contextlib
import json
import os
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import threading
from typing import override
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "player"))
import dependencies
import session


class SessionTests(unittest.TestCase):
    def test_stale_cleanup_leaves_unowned_runtime_directories_alone(self) -> None:
        state = session.private_directory(self.root / "state")
        with tempfile.TemporaryDirectory(prefix="osvp-unowned-", dir="/private/tmp") as folder:
            path = Path(folder)
            sentinel = path / "preserved"
            sentinel.write_text("external")
            record = {"identity": "unowned", "pid": 42, "socket": str(path / "mpv.sock")}
            session.atomic_json(state / "session.json", record)
            session.clear_stale_player(state, record)
            self.assertTrue(sentinel.is_file())
            self.assertFalse((state / "session.json").exists())

    @override
    def setUp(self) -> None:
        self.assertEqual(Path(session.__file__).resolve(), ROOT / "player/session.py")
        self.directory = tempfile.TemporaryDirectory()
        self.root = Path(self.directory.name).resolve()
        self.addCleanup(self.directory.cleanup)
        self.files = []
        for name in ("first movie.mkv", "second ü.mkv", "third.mkv"):
            path = self.root / name
            path.write_bytes(b"fixture")
            self.files.append(str(path))

    def test_ipc_matches_response_ids_with_interleaved_events(self) -> None:
        address = str(self.root / "mpv.sock")
        server = socket.socket(socket.AF_UNIX)
        self.addCleanup(server.close)
        server.bind(address)
        server.listen(1)
        observed: list[object] = []

        def serve() -> None:
            peer, _ = server.accept()
            with peer, peer.makefile("rwb") as stream:
                raw: object = json.loads(stream.readline())
                request = session.require_object(raw)
                observed.append(request["command"])
                stream.write(b'{"event":"file-loaded"}\n')
                stream.write(b'{"request_id":true,"error":"success","data":"wrong reply"}\n')
                reply = {"request_id": request["request_id"], "error": "success", "data": {"w": 320}}
                stream.write((json.dumps(reply) + "\n").encode())
                stream.flush()

        thread = threading.Thread(target=serve)
        thread.start()
        client = session.MpvClient(address)
        self.addCleanup(client.close)
        expected = {"w": 320}
        commands = [["get_property", "video-out-params"]]
        self.assertEqual(client.command(["get_property", "video-out-params"]), expected)
        self.assertEqual(observed, commands)
        thread.join(2)
        self.assertFalse(thread.is_alive())

    def test_private_state_rejects_symlink_and_creates_owner_only_files(self) -> None:
        state = self.root / "state"
        session.private_directory(state)
        self.assertEqual(state.stat().st_mode & 0o777, 0o700)
        session.atomic_json(state / "event.json", {"status": "error", "message": "failed"})
        self.assertEqual((state / "event.json").stat().st_mode & 0o777, 0o600)
        link = self.root / "linked"
        link.symlink_to(state, target_is_directory=True)
        with self.assertRaises(ValueError):
            session.private_directory(link)

    def test_stale_rendezvous_is_not_a_live_session_and_does_not_signal_pid(self) -> None:
        state = self.root / "state"
        session.private_directory(state)
        session.atomic_json(state / "session.json", {"socket": str(self.root / "missing.sock"), "token": "not-live", "pid": 1})
        self.assertIsNone(session.connect_existing(state))
        self.assertEqual(session.status(state)["status"], "idle")
        self.assertFalse((state / "session.json").exists())

    def test_timed_out_live_probe_does_not_remove_rendezvous_or_spawn_a_worker(self) -> None:
        state = self.root / "state"
        session.private_directory(state)
        record = {"socket": str(self.root / "control.sock"), "token": "busy", "pid": 1}
        session.atomic_json(state / "session.json", record)
        with patch.object(session, "rpc", side_effect=TimeoutError("busy")), patch.object(subprocess, "Popen") as process:
            with self.assertRaises(TimeoutError):
                session.status(state)
            with self.assertRaises(TimeoutError):
                session.open_files(state, self.root, self.files[:1])
        self.assertEqual(session.read_json(state / "session.json"), record)
        process.assert_not_called()

    def test_existing_session_requires_integer_protocol_and_process_id(self) -> None:
        state = session.private_directory(self.root / "state")
        record = {"socket": str(self.root / "control.sock"), "token": "fixture", "pid": 1}
        session.atomic_json(state / "session.json", record)
        for protocol, pid, expected in ((1, 1, record), (True, 1, None), (1, True, None), (1, 1.0, None)):
            reply = {"ok": True, "protocol": protocol, "pid": pid}
            with self.subTest(reply=reply), patch.object(session, "rpc", return_value=reply):
                self.assertEqual(session.connect_existing(state), expected)

    def test_invalid_batch_cannot_start_or_modify_the_player(self) -> None:
        missing = str(self.root / "missing.mkv")
        with patch.object(session, "start_player") as start:
            with self.assertRaisesRegex(ValueError, "readable"):
                session.open_files(self.root / "state", self.root, [self.files[0], missing], "append")
        start.assert_not_called()

    def test_open_ignores_reply_for_another_request_and_preserves_a_literal_media_path(self) -> None:
        movie = str(self.root / "name $(not-a-command) ü.mkv")
        sent: list[dict[str, object]] = []

        class Player:
            closed = False
            identity = None

            def command(self, command: list[str], timeout: float) -> None:
                self.command_name = command[:2]
                raw: object = json.loads(command[2])
                sent.append(session.require_object(raw))
                self.unrelated_reply = True

            def get(self, name: str) -> object:
                if name.endswith("/status"):
                    return {"ok": True, "status": "idle"}
                if self.unrelated_reply:
                    self.unrelated_reply = False
                    return {"id": "previous", "result": {"ok": False}}
                return {"id": sent[0]["id"], "result": {"ok": True, "status": "queued"}}

        player = Player()
        result = session.player_open_request(player, self.root, [movie], "append")
        self.assertEqual(result["status"], "queued")
        command = ["script-message", "open-svpflow-open"]
        expected = [movie]
        self.assertEqual(player.command_name, command)
        self.assertEqual(sent[0]["files"], expected)
        self.assertEqual(sent[0]["action"], "append")

    def test_concurrent_file_opens_share_one_player(self) -> None:
        state = session.private_directory(self.root / "state")
        starts: list[Path] = []
        requested: list[str] = []
        threads = []
        errors: list[Exception] = []
        barrier = threading.Barrier(2)

        class Player:
            def close(self) -> None:
                pass

        def start(state_dir: Path, bundle: Path) -> Player:
            starts.append(bundle)
            session.atomic_json(state_dir / "session.json", {"identity": "active", "pid": 7})
            return Player()

        def request(client: Player, state_dir: Path, files: list[str], action: str,
                    ask_id: str | None = None, *, output: contextlib.ExitStack | None = None) -> dict[str, object]:
            requested.extend(files)
            return {"ok": True, "status": "queued"}

        def opening(path: str) -> None:
            try:
                barrier.wait(timeout=2)
                session.open_files(state, self.root, [path])
            except (OSError, ValueError, RuntimeError) as error:
                errors.append(error)

        def connect(record: dict[str, object]) -> Player | None:
            return Player() if record.get("identity") == "active" else None

        with (
            patch.object(session, "start_player", start),
            patch.object(session, "connect_player", connect),
            patch.object(session, "player_open_request", request),
        ):
            for path in self.files[:2]:
                thread = threading.Thread(target=opening, args=(path,))
                thread.start()
                threads.append(thread)
            for thread in threads:
                thread.join(3)
        self.assertFalse(any(thread.is_alive() for thread in threads))
        self.assertFalse(errors, errors)
        expected = [self.root]
        self.assertEqual(starts, expected)
        self.assertCountEqual(requested, self.files[:2])

    def test_open_rejects_malformed_nested_playback_result(self) -> None:
        class Player:
            closed = False
            identity = None

            def command(self, command: list[str], timeout: float) -> None:
                raw: object = json.loads(command[2])
                self.request_id = session.require_object(raw)["id"]

            def get(self, name: str) -> object:
                return {"id": self.request_id, "result": {"ok": 1, "status": "queued"}}

        with self.assertRaisesRegex(RuntimeError, "playback status"):
            session.player_open_request(Player(), self.root, self.files, "append")

    def test_authentic_player_with_missing_status_keeps_its_session(self) -> None:
        state = session.private_directory(self.root / "state")
        record = {"identity": "active", "pid": 7, "socket": "fixture"}
        session.atomic_json(state / "session.json", record)

        class Player:
            def get(self, name: str) -> object:
                return None

            def close(self) -> None:
                pass

        with patch.object(session, "connect_player", return_value=Player()):
            with self.assertRaisesRegex(RuntimeError, "playback status"):
                session.status(state)
        self.assertEqual(session.read_json(state / "session.json"), record)

    def test_rejected_cold_open_quits_the_new_player(self) -> None:
        commands: list[list[str]] = []

        class Player:
            def command(self, command: list[str], timeout: float) -> None:
                commands.append(command)

            def close(self) -> None:
                pass

        declined = {"ok": False, "status": "error", "message": "The saved settings are invalid"}
        with patch.object(session, "start_player", return_value=Player()), patch.object(session, "player_open_request", return_value=declined):
            self.assertEqual(session.open_files(self.root / "state", self.root, self.files[:1]), declined)
        expected = [["quit"]]
        self.assertEqual(commands, expected)

    def test_owned_runtime_is_registered_before_spawning_player(self) -> None:
        state = session.private_directory(self.root / "state")
        runtime = self.root / "runtime"
        runtime.mkdir(mode=0o700)

        class Process:
            pid = 7

        def spawning(command: list[str], **kwargs: object) -> Process:
            record = session.read_json(state / "session.json")
            owner = session.read_json(runtime / "owner.json")
            self.assertEqual(record["identity"], owner["identity"])
            self.assertEqual(record["socket"], str(runtime / "mpv.sock"))
            self.assertEqual(kwargs["stdout"], subprocess.DEVNULL)
            self.assertEqual(kwargs["stderr"], subprocess.DEVNULL)
            return Process()

        check: dependencies.EnvironmentCheck = {
            "ready": True, "needs_homebrew": False, "needs_dependencies": False,
            "message": "", "components": [], "runtime": {"mpv": "/fixture/mpv"},
        }
        environment: dict[str, str] = {}
        with (
            patch("dependencies.inspect_environment", return_value=check),
            patch("dependencies.plugin_directory", return_value=self.root),
            patch("launch.runtime_environment", return_value=environment),
            patch.object(tempfile, "mkdtemp", return_value=str(runtime)),
            patch.object(subprocess, "Popen", spawning),
            patch.object(session, "connect_player", return_value=object()),
        ):
            session.start_player(state, self.root)
        self.assertEqual(session.read_json(state / "session.json")["pid"], 7)
        self.assertFalse((state / "playback.log").exists())

    def run_detached(self, request: dict[str, object]) -> tuple[int, bytes, bytes]:
        address = str(self.root / "launch.sock")
        with socket.socket(socket.AF_UNIX) as server:
            server.settimeout(4)
            server.bind(address)
            server.listen(1)
            with subprocess.Popen([sys.executable, "-I", "-B", str(ROOT / "player/session.py"), address],
                                  stdout=subprocess.PIPE, stderr=subprocess.PIPE) as child:
                try:
                    connection, _ = server.accept()
                    with connection:
                        connection.sendall(json.dumps(request).encode())
                    output, diagnostics = child.communicate(timeout=4)
                finally:
                    if child.poll() is None:
                        child.kill()
        return child.returncode, output, diagnostics

    def test_detached_player_rejects_non_string_environment_before_exec(self) -> None:
        code, output, diagnostics = self.run_detached({"command": ["/usr/bin/true"], "environment": {"KEY": ["bad"]}})
        self.assertNotEqual(code, 0)
        self.assertEqual(output, b"")
        self.assertIn(b"Invalid launch environment", diagnostics)

    def test_detached_player_executes_the_launch_request_with_silent_output(self) -> None:
        command = [sys.executable, "-I", "-B", str(Path(__file__).resolve()), "--emit-child-output"]
        code, output, diagnostics = self.run_detached({"command": command, "environment": {"OPEN_SVPFLOW_TEST_EXIT": "37"}})
        self.assertEqual(code, 37)
        self.assertEqual((output, diagnostics), (b"", b""))


if __name__ == "__main__":
    if sys.argv[1:] == ["--emit-child-output"]:
        print("output")
        print("error", file=sys.stderr)
        raise SystemExit(int(os.environ["OPEN_SVPFLOW_TEST_EXIT"]))
    unittest.main()
