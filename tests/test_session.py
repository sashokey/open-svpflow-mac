import json
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import threading
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "player"))
try:
    import session
except ImportError:
    session = None

class SessionTests(unittest.TestCase):
    def test_stale_cleanup_leaves_unowned_runtime_directories_alone(self):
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

    def setUp(self):
        self.assertIsNotNone(session, "The independent playback session is missing")
        self.directory = tempfile.TemporaryDirectory()
        self.root = Path(self.directory.name).resolve()
        self.addCleanup(self.directory.cleanup)
        self.files = []
        for name in ("first movie.mkv", "second ü.mkv", "third.mkv"):
            path = self.root / name
            path.write_bytes(b"fixture")
            self.files.append(str(path))

    def test_ipc_matches_response_ids_with_interleaved_events(self):
        address = str(self.root / "mpv.sock")
        server = socket.socket(socket.AF_UNIX)
        self.addCleanup(server.close)
        server.bind(address)
        server.listen(1)
        observed = []
        def serve():
            peer, _ = server.accept()
            with peer, peer.makefile("rwb") as stream:
                request = json.loads(stream.readline())
                observed.append(request["command"])
                stream.write(b'{"event":"file-loaded"}\n')
                stream.write((json.dumps({"request_id": request["request_id"], "error": "success", "data": {"w": 320}}) + "\n").encode())
                stream.flush()
        thread = threading.Thread(target=serve)
        thread.start()
        client = session.MpvClient(address)
        self.addCleanup(client.close)
        self.assertEqual(client.command(["get_property", "video-out-params"]), {"w": 320})
        self.assertEqual(observed, [["get_property", "video-out-params"]])
        thread.join(2)
        self.assertFalse(thread.is_alive())

    def test_private_state_rejects_symlink_and_creates_owner_only_files(self):
        state = self.root / "state"
        session.private_directory(state)
        self.assertEqual(state.stat().st_mode & 0o777, 0o700)
        session.atomic_json(state / "event.json", {"status": "error", "message": "failed"})
        self.assertEqual((state / "event.json").stat().st_mode & 0o777, 0o600)
        link = self.root / "linked"
        link.symlink_to(state, target_is_directory=True)
        with self.assertRaises(ValueError):
            session.private_directory(link)

    def test_stale_rendezvous_is_not_a_live_session_and_does_not_signal_pid(self):
        state = self.root / "state"
        session.private_directory(state)
        session.atomic_json(state / "session.json", {"socket": str(self.root / "missing.sock"), "token": "not-live", "pid": 1})
        self.assertIsNone(session.connect_existing(state))
        self.assertEqual(session.status(state)["status"], "idle")
        self.assertFalse((state / "session.json").exists())

    def test_timed_out_live_probe_does_not_remove_rendezvous_or_spawn_a_worker(self):
        state = self.root / "state"
        session.private_directory(state)
        record = {"socket": str(self.root / "control.sock"), "token": "busy", "pid": 1}
        session.atomic_json(state / "session.json", record)
        with patch.object(session, "rpc", side_effect=TimeoutError("busy")), patch.object(session.subprocess, "Popen") as process:
            with self.assertRaises(TimeoutError):
                session.status(state)
            with self.assertRaises(TimeoutError):
                session.open_files(state, self.root, self.files[:1])
        self.assertEqual(session.read_json(state / "session.json"), record)
        process.assert_not_called()


    def test_invalid_batch_cannot_start_or_modify_the_player(self):
        missing = str(self.root / "missing.mkv")
        with patch.object(session, "start_player") as start:
            with self.assertRaisesRegex(ValueError, "readable"):
                session.open_files(self.root / "state", self.root, [self.files[0], missing], "append")
        start.assert_not_called()

    def test_open_ignores_reply_for_another_request_and_preserves_a_literal_media_path(self):
        movie = str(self.root / "name $(not-a-command) ü.mkv")
        sent = []

        class Player:
            closed = False

            def command(self, command, timeout):
                self.command_name = command[:2]
                sent.append(json.loads(command[2]))
                self.unrelated_reply = True

            def get(self, name):
                if name.endswith("/status"):
                    return {"ok": True, "status": "idle"}
                if self.unrelated_reply:
                    self.unrelated_reply = False
                    return {"id": "previous", "result": {"ok": False}}
                return {"id": sent[0]["id"], "result": {"ok": True, "status": "queued"}}

        player = Player()
        result = session.player_open_request(player, self.root, [movie], "append")
        self.assertEqual(result["status"], "queued")
        self.assertEqual(player.command_name, ["script-message", "open-svpflow-open"])
        self.assertEqual(sent[0]["files"], [movie])
        self.assertEqual(sent[0]["action"], "append")

    def test_concurrent_file_opens_share_one_player(self):
        state = session.private_directory(self.root / "state")
        starts = []
        requested = []
        threads = []
        errors = []
        barrier = threading.Barrier(2)

        class Player:
            def close(self):
                pass

        def start(state_dir, bundle):
            starts.append(bundle)
            session.atomic_json(state_dir / "session.json", {"identity": "active", "pid": 7})
            return Player()

        def request(client, state_dir, files, action, ask_id=None):
            requested.extend(files)
            return {"ok": True, "status": "queued"}

        def opening(path):
            try:
                barrier.wait(timeout=2)
                session.open_files(state, self.root, [path])
            except (OSError, ValueError, RuntimeError) as error:
                errors.append(error)

        def connect(record):
            return Player() if record.get("identity") == "active" else None

        with (
            patch.object(session, "start_player", side_effect=start),
            patch.object(session, "connect_player", side_effect=connect),
            patch.object(session, "player_open_request", side_effect=request),
        ):
            for path in self.files[:2]:
                thread = threading.Thread(target=opening, args=(path,))
                thread.start()
                threads.append(thread)
            for thread in threads:
                thread.join(3)
        self.assertFalse(any(thread.is_alive() for thread in threads))
        self.assertEqual(errors, [])
        self.assertEqual(starts, [self.root])
        self.assertCountEqual(requested, self.files[:2])

    def test_authentic_player_with_missing_status_keeps_its_session(self):
        state = session.private_directory(self.root / "state")
        record = {"identity": "active", "pid": 7, "socket": "fixture"}
        session.atomic_json(state / "session.json", record)

        class Player:
            def get(self, name):
                return None

            def close(self):
                pass

        with patch.object(session, "connect_player", return_value=Player()):
            with self.assertRaisesRegex(RuntimeError, "playback status"):
                session.status(state)
        self.assertEqual(session.read_json(state / "session.json"), record)

    def test_rejected_cold_open_quits_the_new_player(self):
        commands = []

        class Player:
            def command(self, command, timeout):
                commands.append(command)

            def close(self):
                pass

        declined = {"ok": False, "status": "error", "message": "The saved settings are invalid"}
        with patch.object(session, "start_player", return_value=Player()), patch.object(session, "player_open_request", return_value=declined):
            self.assertEqual(session.open_files(self.root / "state", self.root, self.files[:1]), declined)
        self.assertEqual(commands, [["quit"]])

    def test_owned_runtime_is_registered_before_spawning_player(self):
        state = session.private_directory(self.root / "state")
        runtime = self.root / "runtime"
        runtime.mkdir(mode=0o700)

        class Process:
            pid = 7

        def spawning(*args, **kwargs):
            record = session.read_json(state / "session.json")
            owner = session.read_json(runtime / "owner.json")
            self.assertEqual(record["identity"], owner["identity"])
            self.assertEqual(record["socket"], str(runtime / "mpv.sock"))
            self.assertEqual(kwargs["stdout"], session.subprocess.DEVNULL)
            self.assertEqual(kwargs["stderr"], session.subprocess.DEVNULL)
            return Process()

        with (
            patch("dependencies.inspect_environment", return_value={"ready": True, "runtime": {"mpv": "/fixture/mpv"}}),
            patch("dependencies.plugin_directory", return_value=self.root),
            patch("launch.runtime_environment", return_value={}),
            patch.object(session.tempfile, "mkdtemp", return_value=str(runtime)),
            patch.object(session.subprocess, "Popen", side_effect=spawning),
            patch.object(session, "connect_player", return_value=object()),
        ):
            session.start_player(state, self.root)
        self.assertEqual(session.read_json(state / "session.json")["pid"], 7)
        self.assertFalse((state / "playback.log").exists())

    def test_detached_player_executes_the_launch_request_with_silent_output(self):
        address = str(self.root / "launch.sock")
        command = [sys.executable, "-c", "import os, sys; print('output'); print('error', file=sys.stderr); "
                   "sys.exit(int(os.environ['OPEN_SVPFLOW_TEST_EXIT']))"]
        with socket.socket(socket.AF_UNIX) as server:
            server.settimeout(4)
            server.bind(address)
            server.listen(1)
            with subprocess.Popen([sys.executable, "-B", str(ROOT / "player/session.py"), address],
                                  stdout=subprocess.PIPE, stderr=subprocess.PIPE) as child:
                try:
                    connection, _ = server.accept()
                    with connection:
                        request = {"command": command, "environment": {"OPEN_SVPFLOW_TEST_EXIT": "37"}}
                        connection.sendall(json.dumps(request).encode())
                    output, diagnostics = child.communicate(timeout=4)
                finally:
                    if child.poll() is None:
                        child.kill()
        self.assertEqual(child.returncode, 37)
        self.assertEqual((output, diagnostics), (b"", b""))


if __name__ == "__main__":
    unittest.main()
