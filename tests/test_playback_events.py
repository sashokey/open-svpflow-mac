from concurrent.futures import ThreadPoolExecutor
import io
import json
import os
from pathlib import Path
import sys
import tempfile
from typing import override
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "player"))
import application
import session


class PlaybackEvents(unittest.TestCase):
    @override
    def setUp(self) -> None:
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = session.private_directory(directory.name)
        self.movie = self.root / "current.mkv"
        self.movie.touch()
        self.slot = self.root / "event.json"
        self.first = self.failure("a", "first")
        self.second = self.failure("b", "second")
        self.started: dict[str, object] = {"ok": True, "status": "started", "playback": {"title": "current"}}

    @staticmethod
    def failure(owner: str, message: str) -> dict[str, object]:
        return {"ok": False, "status": "error", "failure_id": owner * 32 + "-1",
                "message": message, "file_title": message + ".mkv", "rate_error": True}

    def publish(self, owner: str, value: dict[str, object]) -> Path:
        path = self.root / ("event-" + owner * 32 + ".json")
        session.atomic_json(path, value)
        return path

    def test_open_before_poll_keeps_undelivered_failure(self) -> None:
        session.atomic_json(self.slot, self.first)
        with (patch.object(session, "start_player"),
              patch.object(session, "player_open_request", return_value=self.started)):
            result = session.open_files(self.root, ROOT, [str(self.movie)])
        self.assertEqual(result["status"], "started")
        self.assertEqual(session.status(self.root), self.first)

    def test_failed_start_cannot_discard_previous_failure(self) -> None:
        session.atomic_json(self.slot, self.first)
        with patch.object(session, "start_player", side_effect=RuntimeError("startup failed")):
            with self.assertRaisesRegex(RuntimeError, "startup failed"):
                session.open_files(self.root, ROOT, [str(self.movie)])
        self.assertEqual(session.status(self.root), self.first)

    def test_replacement_during_read_survives_consumption(self) -> None:
        session.atomic_json(self.slot, self.first)
        read = session.read_json

        def replace(path: str | Path) -> dict[str, object]:
            result = read(path)
            if result == self.first:
                session.atomic_json(self.slot, self.second)
            return result

        with patch.object(session, "read_json", replace):
            self.assertEqual(session.status(self.root), self.first)
        self.assertEqual(session.status(self.root), self.second)
        self.assertEqual(session.status(self.root)["status"], "idle")

    def test_failures_are_delivered_in_order_once(self) -> None:
        second = self.publish("b", self.second)
        first = self.publish("a", self.first)
        os.utime(first, (10, 10))
        os.utime(second, (20, 20))
        self.assertEqual(session.status(self.root), self.first)
        self.assertEqual(session.status(self.root), self.second)
        self.assertEqual(session.status(self.root)["status"], "idle")

    def test_concurrent_status_requests_consume_one_failure_once(self) -> None:
        self.publish("a", self.first)
        with ThreadPoolExecutor(max_workers=2) as pool:
            calls = [pool.submit(session.status, self.root) for _ in range(2)]
            results = [call.result(timeout=3) for call in calls]
        self.assertEqual(results.count(self.first), 1)
        self.assertEqual(sum(r["status"] == "idle" for r in results), 1)

    def test_active_status_preserves_current_playback_and_reports_earlier_failure(self) -> None:
        started = self.started

        class Active:
            def get(self, name: str) -> dict[str, object]:
                return started

            def close(self) -> None:
                pass

        self.publish("a", self.first)
        with patch.object(session, "connect_player", return_value=Active()):
            result = application.dispatch("status", {}, self.root, ROOT)
            self.assertEqual(result.get("previous_failure"), self.first)
            self.assertEqual(result["playback"], self.started["playback"])
            self.assertEqual(application.dispatch("status", {}, self.root, ROOT), self.started)

    def test_successful_open_delivers_old_error_without_failing_the_new_movie(self) -> None:
        session.atomic_json(self.slot, self.first)
        with (patch.object(session, "start_player"),
              patch.object(session, "player_open_request", return_value=self.started)):
            result = application.dispatch("open", {"files": [str(self.movie)]}, self.root, ROOT)
        self.assertEqual(result["status"], "started")
        self.assertIs(result["ok"], True)
        self.assertEqual(result.get("previous_failure"), self.first)
        self.assertEqual(session.status(self.root)["status"], "idle")

    def test_disconnected_player_cannot_report_another_sessions_error(self) -> None:
        session.atomic_json(self.slot, self.first)
        session.atomic_json(self.root / "session.json", {"identity": "b" * 32})
        player = Disconnected()
        with self.assertRaisesRegex(ConnectionResetError, "new player disconnected"):
            session.player_open_request(player, self.root, [], "append")
        self.publish("b", self.second)
        result = session.player_open_request(player, self.root, [], "append")
        self.assertEqual(result, self.second)
        self.assertEqual(session.status(self.root), self.first)
        self.assertEqual(session.status(self.root)["status"], "idle")

    def test_symlinks_and_foreign_paths_are_not_consumed(self) -> None:
        other = self.root / "unrelated.json"
        session.atomic_json(other, self.first)
        self.slot.symlink_to(other)
        linked = self.root / ("event-" + "c" * 32 + ".json")
        linked.symlink_to(other)
        self.publish("b", self.second)
        self.assertEqual(session.status(self.root), self.second)
        self.assertEqual(session.status(self.root)["status"], "idle")
        self.assertTrue(linked.is_symlink() and self.slot.is_symlink())
        self.assertEqual(session.read_json(other), self.first)

    def test_open_failure_does_not_reappear_on_relaunch(self) -> None:
        self.publish("b", self.second)
        session.atomic_json(self.root / "session.json", {"identity": "b" * 32})
        request: dict[str, object] = {"files": [str(self.movie)]}
        with patch.object(session, "connect_player", return_value=Disconnected()):
            self.assertEqual(application.dispatch("open", request, self.root, ROOT), self.second)
        self.assertEqual(application.dispatch("status", {}, self.root, ROOT)["status"], "idle")

    def test_live_error_is_delivered_once_across_clients(self) -> None:
        error = dict(self.first, recorded=True)

        class Live:
            def get(self, name: str) -> dict[str, object]:
                return error

            def close(self) -> None:
                pass

        self.publish("a", self.first)
        session.atomic_json(self.root / "session.json", {"identity": "a" * 32})
        with patch.object(session, "connect_player", return_value=Live()), ThreadPoolExecutor(max_workers=2) as pool:
            calls = [pool.submit(application.dispatch, "status", {}, self.root, ROOT) for _ in range(2)]
            results = [call.result(timeout=3) for call in calls]
        self.assertEqual(sum(r.get("failure_id") == self.first["failure_id"] for r in results), 1)
        self.assertEqual(application.dispatch("status", {}, self.root, ROOT)["status"], "idle")

    def test_invalid_events_cannot_block_a_valid_failure(self) -> None:
        bad = self.publish("a", self.first)
        invalid_id = dict(self.first, failure_id="a" * 32 + "-invalid")
        invalid_flag = dict(self.first, rate_error="false")
        invalid_title = dict(self.first, file_title=123)
        for data in (b"{", b'{"ok":false,"status":"error","failure_id":"bad","message":"not this session"}',
                     json.dumps(invalid_id).encode(), json.dumps(invalid_flag).encode(), json.dumps(invalid_title).encode(),
                     b'{"ok":false,"status":"error","failure_id":"' + b"a" * 32 + b'-1","message":"bad","x":NaN}',
                     b'{"ok":false,"status":"error","failure_id":"' + b"a" * 32 + b'-1","message":"\\ud800"}',
                     b"[" * 2000 + b"]" * 2000):
            with self.subTest(data=data[:16]):
                bad.write_bytes(data)
                os.utime(bad, (1, 1))
                self.publish("b", self.second)
                self.assertEqual(session.status(self.root), self.second)

    def test_extra_failure_fields_cannot_break_the_current_movie_response(self) -> None:
        previous = dict(self.first, after_start="menu_bar")
        for status in ("started", "queued"):
            current = dict(self.started, status=status, after_start="keep_open")
            expected: dict[str, object] = {**current, "previous_failure": previous}
            self.publish("a", dict(previous, ignored=10**400, recorded=True))
            with (self.subTest(status=status), patch.object(session, "start_player"),
                  patch.object(session, "player_open_request", return_value=current)):
                result = application.dispatch("open", {"files": [str(self.movie)]}, self.root, ROOT)
                self.assertEqual(result, expected)
                self.assertEqual(session.status(self.root)["status"], "idle")

    def test_standalone_failures_only_return_known_fields(self) -> None:
        event = dict(self.first, after_start="quit_app")
        for path in (self.slot, self.root / ("event-" + "a" * 32 + ".json")):
            with self.subTest(path=path.name):
                session.atomic_json(path, dict(event, nested=[{"value": -(10**400)}], playback=self.started))
                self.assertEqual(session.status(self.root), event)
                self.assertEqual(session.status(self.root)["status"], "idle")

    def test_failed_output_keeps_the_original_record_until_retry(self) -> None:
        event = dict(self.first, after_start="keep_open")
        path = self.publish("a", dict(event, extra="ignored"))
        original = path.read_bytes()
        with patch.object(sys, "stdin", io.StringIO("{}")), patch.object(sys, "stdout", BrokenOutput()):
            with self.assertRaises(BrokenPipeError):
                application.main(["status", "--state-dir", str(self.root), "--bundle-root", str(ROOT)])
        self.assertTrue(path.is_file())
        self.assertEqual(path.read_bytes(), original)
        self.assertEqual(session.status(self.root), event)
        self.assertFalse(path.exists())

    def test_interrupted_open_preserves_extra_fields_on_disk_until_delivery(self) -> None:
        path = self.publish("b", dict(self.second, ignored=10**400))
        original = path.read_bytes()
        session.atomic_json(self.root / "session.json", {"identity": "b" * 32})
        request: dict[str, object] = {"files": [str(self.movie)]}
        with patch.object(session, "connect_player", return_value=Disconnected()):
            with (patch.object(sys, "stdin", io.StringIO(json.dumps(request))), patch.object(sys, "stdout", BrokenOutput()),
                  self.assertRaises(BrokenPipeError)):
                application.main(["open", "--state-dir", str(self.root), "--bundle-root", str(ROOT)])
            self.assertTrue(path.is_file())
            self.assertEqual(path.read_bytes(), original)
            self.assertEqual(application.dispatch("open", request, self.root, ROOT), self.second)
        self.assertEqual(session.status(self.root)["status"], "idle")

    def test_invalid_after_start_does_not_block_the_next_failure(self) -> None:
        for value in (10**400, "unknown", None):
            with self.subTest(value=value):
                invalid = self.publish("a", dict(self.first, after_start=value))
                os.utime(invalid, (1, 1))
                self.publish("b", self.second)
                self.assertEqual(session.status(self.root), self.second)
                self.assertTrue(invalid.exists())

    def test_failed_output_retains_failure_for_next_client(self) -> None:
        self.publish("b", self.second)
        with patch.object(sys, "stdin", io.StringIO("{}")), patch.object(sys, "stdout", BrokenOutput()):
            with self.assertRaises(BrokenPipeError):
                application.main(["status", "--state-dir", str(self.root), "--bundle-root", str(ROOT)])
        self.assertEqual(session.status(self.root), self.second)

    def test_failed_request_cleanup_does_not_acknowledge_an_unreturned_failure(self) -> None:
        class Player:
            def close(self) -> None:
                raise OSError("close failed")

        self.publish("a", self.first)
        request = {"files": [str(self.movie)]}
        with (patch.object(session, "connect_player", return_value=Player()),
              patch.object(session, "player_open_request", return_value=self.started),
              patch.object(sys, "stdin", io.StringIO(json.dumps(request))),
              patch.object(sys, "stdout", io.StringIO())):
            self.assertEqual(application.main(["open", "--state-dir", str(self.root), "--bundle-root", str(ROOT)]), 1)
        self.assertEqual(session.status(self.root), self.first)

    def test_failure_written_by_current_player_is_not_history(self) -> None:
        self.publish("b", self.second)
        session.atomic_json(self.root / "session.json", {"identity": "b" * 32})
        with (patch.object(session, "connect_player"),
              patch.object(session, "player_open_request", return_value=self.started)):
            result = application.dispatch("open", {"files": [str(self.movie)]}, self.root, ROOT)
        self.assertNotIn("previous_failure", result)
        self.assertEqual(session.status(self.root), self.second)


class BrokenOutput(io.StringIO):
    @override
    def flush(self) -> None:
        if not self.closed and self.getvalue():
            raise BrokenPipeError("consumer stopped")


class Disconnected:
    closed = True
    identity = "b" * 32

    def command(self, command: list[str], timeout: float) -> None:
        raise ConnectionResetError("new player disconnected")

    def get(self, name: str) -> object:
        raise AssertionError(name)

    def close(self) -> None:
        pass
