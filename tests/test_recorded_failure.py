from concurrent.futures import ThreadPoolExecutor
import contextlib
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
from test_playback_events import BrokenOutput


class LivePlayer:
    closed = False
    identity = "a" * 32

    def __init__(self, event: dict[str, object]) -> None:
        self.result = dict(event, recorded=True)

    def command(self, command: list[str], timeout: float) -> None:
        if command[0] != "script-message":
            raise AssertionError(command[0])

    def get(self, name: str) -> dict[str, object]:
        if name == session.PLAYER_PROPERTY + "reply":
            return {}
        if name != session.PLAYER_PROPERTY + "status":
            raise AssertionError(name)
        return self.result

    def close(self) -> None:
        pass


class RecordedFailureTests(unittest.TestCase):
    @override
    def setUp(self) -> None:
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = session.private_directory(directory.name)
        self.movie = self.root / "current.mkv"
        self.movie.touch()
        self.owner = "a" * 32
        self.path = self.root / ("event-" + self.owner + ".json")
        self.event: dict[str, object] = {
            "ok": False, "status": "error", "failure_id": self.owner + "-1",
            "message": "Display refresh rate is unavailable.", "file_title": "first.mkv", "rate_error": True,
        }
        session.atomic_json(self.root / "session.json", {"identity": self.owner})

    def test_bad_record_does_not_hide_a_valid_live_failure(self) -> None:
        invalid = dict(self.event, file_title=123)
        nonfinite = dict(self.event, ignored=float("nan"))
        for data in (b"{", b"[]", json.dumps(invalid).encode(), json.dumps(nonfinite).encode(), b"[" * 2000 + b"]" * 2000):
            with self.subTest(length=len(data)), patch.object(session, "connect_player", return_value=LivePlayer(self.event)):
                self.path.write_bytes(data)
                self.assertEqual(session.status(self.root), self.event)
                self.assertFalse(self.path.exists())
                self.assertEqual(session.status(self.root)["status"], "idle")

    def test_read_error_and_two_consumers_do_not_hide_or_repeat_a_live_failure(self) -> None:
        session.atomic_json(self.path, self.event)
        read = session.read_json

        def denied(path: str | Path) -> dict[str, object]:
            if Path(path) == self.path:
                raise PermissionError("fixture")
            return read(path)

        with (patch.object(session, "read_json", denied),
              patch.object(session, "connect_player", return_value=LivePlayer(self.event)),
              ThreadPoolExecutor(max_workers=2) as pool):
            calls = [pool.submit(session.status, self.root) for _ in range(2)]
            results = [call.result(timeout=3) for call in calls]
        self.assertEqual(results.count(self.event), 1)
        self.assertEqual(sum(r["status"] == "idle" for r in results), 1)
        self.assertEqual(session.status(self.root)["status"], "idle")

    def test_repair_survives_failed_output_and_player_exit(self) -> None:
        self.path.write_bytes(b"{")
        with (patch.object(session, "connect_player", return_value=LivePlayer(self.event)),
              patch.object(sys, "stdin", io.StringIO("{}")), patch.object(sys, "stdout", BrokenOutput())):
            with self.assertRaises(BrokenPipeError):
                application.main(["status", "--state-dir", str(self.root), "--bundle-root", str(ROOT)])
        self.assertEqual(session.read_json(self.path), self.event)
        self.assertEqual(session.status(self.root), self.event)
        self.assertEqual(session.status(self.root)["status"], "idle")

    def test_recorded_but_absent_is_already_delivered(self) -> None:
        with patch.object(session, "connect_player", return_value=LivePlayer(self.event)):
            self.assertEqual(session.status(self.root)["status"], "idle")
        self.assertFalse(self.path.exists())

    def test_equal_timestamps_keep_filename_order_independent_of_inode(self) -> None:
        paths = [self.root / "one", self.root / "two"]
        for path in paths:
            path.touch(mode=0o600)
        if paths[0].stat().st_ino < paths[1].stat().st_ino:
            paths.reverse()
        for source, owner in zip(paths, ("a" * 32, "b" * 32), strict=True):
            target = source.rename(self.root / ("event-" + owner + ".json"))
            record = dict(self.event, failure_id=owner + "-1")
            target.write_text(json.dumps(record))
            os.utime(target, ns=(1_000_000_000, 1_000_000_000))
        self.assertEqual(session.status(self.root), self.event)
        self.assertEqual(session.status(self.root)["failure_id"], "b" * 32 + "-1")

    def test_idle_output_failure_is_not_reinterpreted_as_a_file_error(self) -> None:
        different = dict(self.event, failure_id=self.owner + "-2")
        session.atomic_json(self.path, different)
        with (patch.object(session, "connect_player", return_value=LivePlayer(self.event)),
              patch.object(sys, "stdin", io.StringIO("{}")), patch.object(sys, "stdout", BrokenOutput())):
            with self.assertRaisesRegex(BrokenPipeError, "consumer stopped"):
                application.main(["status", "--state-dir", str(self.root), "--bundle-root", str(ROOT)])
        self.assertEqual(session.read_json(self.path), different)
        self.assertEqual(session.status(self.root), different)

    def test_no_new_file_is_needed_to_remember_delivery(self) -> None:
        self.path.write_bytes(b"{")
        for name in ("events.lock", "startup.lock"):
            (self.root / name).touch(mode=0o600)
        original = os.open

        def existing(path: str | Path, flags: int, mode: int = 0o777) -> int:
            if flags & os.O_CREAT and not Path(path).exists():
                raise PermissionError("cannot create files")
            return original(path, flags, mode)

        with (patch.object(session, "connect_player", return_value=LivePlayer(self.event)),
              patch.object(os, "open", existing)):
            self.assertEqual(session.status(self.root), self.event)
            self.assertEqual(session.status(self.root)["status"], "idle")
        self.assertEqual(self.path.read_bytes(), b"{")

    def test_failed_repair_still_returns_the_verified_live_failure(self) -> None:
        self.path.write_bytes(b"{")
        with (patch.object(session, "connect_player", return_value=LivePlayer(self.event)),
              patch.object(session, "atomic_json", side_effect=PermissionError("fixture"))):
            self.assertEqual(session.status(self.root), self.event)
            self.assertEqual(session.status(self.root)["status"], "idle")
        self.assertEqual(self.path.read_bytes(), b"{")

    def test_temporary_read_error_does_not_replace_another_attempt(self) -> None:
        different = dict(self.event, failure_id=self.owner + "-2", message="different attempt")
        session.atomic_json(self.path, different)
        original = self.path.read_bytes()
        read = session.read_json

        def denied(path: str | Path) -> dict[str, object]:
            if Path(path) == self.path:
                raise PermissionError("fixture")
            return read(path)

        with patch.object(session, "read_json", denied), patch.object(session, "connect_player", return_value=LivePlayer(self.event)):
            self.assertEqual(session.status(self.root), self.event)
            self.assertEqual(self.path.read_bytes(), original)
            self.assertEqual(session.status(self.root)["status"], "idle")
        self.assertEqual(session.status(self.root), different)
        self.assertEqual(session.status(self.root)["status"], "idle")

    def test_unavailable_metadata_does_not_discard_live_data_or_touch_the_file(self) -> None:
        session.atomic_json(self.path, self.event)
        original = self.path.read_bytes()
        lstat = Path.lstat

        def denied(path: Path) -> os.stat_result:
            if path == self.path:
                raise PermissionError("fixture")
            return lstat(path)

        with patch.object(Path, "lstat", denied), patch.object(session, "connect_player", return_value=LivePlayer(self.event)):
            self.assertEqual(session.status(self.root), self.event)
            self.assertEqual(self.path.read_bytes(), original)
            self.assertEqual(session.status(self.root)["status"], "idle")
        self.assertEqual(session.status(self.root)["status"], "idle")

    def test_corrupt_content_with_a_different_id_is_never_replaced(self) -> None:
        for identifier in (self.owner + "-2", "b" * 32 + "-1"):
            record = dict(self.event, failure_id=identifier, file_title=42)
            session.atomic_json(self.path, record)
            with self.subTest(identifier=identifier), patch.object(session, "connect_player", return_value=LivePlayer(self.event)):
                self.assertEqual(session.status(self.root)["status"], "idle")
                self.assertEqual(session.read_json(self.path), record)

    def test_owner_is_bound_before_the_reply_even_if_the_session_changes(self) -> None:
        record = self.root / "session.json"

        class ChangingPlayer(LivePlayer):
            @override
            def get(self, name: str) -> dict[str, object]:
                session.atomic_json(record, {"identity": "b" * 32})
                return super().get(name)

        for command in ("open", "status"):
            session.atomic_json(record, {"identity": self.owner})
            self.path.write_bytes(b"{")
            with self.subTest(command=command), patch.object(session, "connect_player", return_value=ChangingPlayer(self.event)):
                request: dict[str, object] = {"files": [str(self.movie)]} if command == "open" else {}
                self.assertEqual(application.dispatch(command, request, self.root, ROOT), self.event)
                self.assertFalse(self.path.exists())

    def test_reply_cannot_consume_another_players_failure_after_shutdown(self) -> None:
        record = self.root / "session.json"
        other = self.root / ("event-" + "b" * 32 + ".json")
        foreign = dict(self.event, failure_id="b" * 32 + "-1")

        class ExitingPlayer(LivePlayer):
            @override
            def get(self, name: str) -> dict[str, object]:
                record.unlink(missing_ok=True)
                return super().get(name)

        for command in ("open", "status"):
            for content in (b"{", json.dumps(foreign).encode()):
                session.atomic_json(record, {"identity": self.owner})
                other.write_bytes(content)
                with self.subTest(command=command, length=len(content)), patch.object(session, "connect_player", return_value=ExitingPlayer(foreign)):
                    request: dict[str, object] = {"files": [str(self.movie)]} if command == "open" else {}
                    result = application.dispatch(command, request, self.root, ROOT)
                    self.assertNotIn("failure_id", result)
                    self.assertEqual(other.read_bytes(), content)

    def test_unrelated_corrupt_record_is_not_a_receipt_for_the_live_error(self) -> None:
        other = self.root / ("event-" + "b" * 32 + ".json")
        other.write_bytes(b"{")
        with patch.object(session, "connect_player", return_value=LivePlayer(self.event)):
            self.assertEqual(session.status(self.root)["status"], "idle")
        self.assertEqual(other.read_bytes(), b"{")
        self.assertFalse(self.path.exists())

    def test_foreign_file_and_different_attempt_are_not_replaced(self) -> None:
        other = self.root / ("event-" + "b" * 32 + ".json")
        other.write_bytes(b"{")
        different = dict(self.event, failure_id=self.owner + "-2")
        session.atomic_json(self.path, different)
        with patch.object(session, "connect_player", return_value=LivePlayer(self.event)):
            self.assertEqual(session.status(self.root)["status"], "idle")
        self.assertEqual(other.read_bytes(), b"{")
        self.assertEqual(session.read_json(self.path), different)

    def test_invalid_live_message_cannot_replace_or_consume_a_broken_record(self) -> None:
        self.path.write_bytes(b"{")
        for invalid in (dict(self.event, rate_error="bad"), dict(self.event, message=chr(0xD800)),
                        dict(self.event, failure_id="b" * 32 + "-1")):
            with self.subTest(), patch.object(session, "connect_player", return_value=LivePlayer(invalid)):
                self.assertEqual(session.status(self.root)["status"], "idle")
                self.assertEqual(self.path.read_bytes(), b"{")

    def test_bad_identifier_is_not_a_valid_foreign_attempt(self) -> None:
        identifiers: tuple[object, ...] = (None, False, 23, "", self.owner + "-invalid")
        for value in identifiers:
            with self.subTest(value=value), patch.object(session, "connect_player", return_value=LivePlayer(self.event)):
                session.atomic_json(self.path, dict(self.event, failure_id=value))
                self.assertEqual(session.status(self.root), self.event)
                self.assertFalse(self.path.exists())

    def test_damaged_text_is_restored_before_output(self) -> None:
        session.atomic_json(self.path, dict(self.event, message="wrong", file_title="wrong.mkv"))
        with (patch.object(session, "connect_player", return_value=LivePlayer(self.event)),
              patch.object(sys, "stdin", io.StringIO("{}")), patch.object(sys, "stdout", BrokenOutput())):
            with self.assertRaises(BrokenPipeError):
                application.main(["status", "--state-dir", str(self.root), "--bundle-root", str(ROOT)])
        self.assertEqual(session.status(self.root), self.event)

    def test_incomplete_receipt_does_not_hide_the_next_one(self) -> None:
        (self.root / "events.lock").write_bytes(b"truncated")
        self.path.write_bytes(b"{")
        with (patch.object(session, "connect_player", return_value=LivePlayer(self.event)),
              patch.object(session, "atomic_json", side_effect=PermissionError("fixture"))):
            self.assertEqual(session.status(self.root), self.event)
            self.assertEqual(session.status(self.root)["status"], "idle")

    def test_interrupted_receipts_cannot_exhaust_the_ledger(self) -> None:
        lock = self.root / "events.lock"
        line = b"\n?" + self.owner.encode() + b"-1\n"
        lock.write_bytes(line * (session.MAX_MESSAGE // len(line)))
        self.path.write_bytes(b"{")
        with (patch.object(session, "connect_player", return_value=LivePlayer(self.event)),
              patch.object(session, "atomic_json", side_effect=PermissionError("fixture"))):
            self.assertEqual(session.status(self.root), self.event)
            self.assertEqual(session.status(self.root)["status"], "idle")
        self.assertLess(lock.stat().st_size, 100)

    def test_new_attempt_arriving_before_confirmation_survives(self) -> None:
        new = dict(self.event, failure_id=self.owner + "-2")
        for live in (True, False):
            with self.subTest(live=live):
                session.atomic_json(self.path, self.event)
                session.atomic_json(self.root / "session.json", {"identity": self.owner})
                player = LivePlayer(self.event) if live else None
                with patch.object(session, "connect_player", return_value=player), contextlib.ExitStack() as output:
                    self.assertEqual(session.status(self.root, output=output), self.event)
                    session.atomic_json(self.path, new)
                self.assertEqual(session.status(self.root), new)

    def test_repair_does_not_overwrite_a_new_attempt_after_reading_corrupt_data(self) -> None:
        self.path.write_bytes(b"{")
        new = dict(self.event, failure_id=self.owner + "-2")
        read = session.read_json

        def replaced(path: str | Path) -> dict[str, object]:
            if Path(path) == self.path:
                session.atomic_json(self.path, new)
                raise ValueError("the first record was corrupt")
            return read(path)

        with patch.object(session, "connect_player", return_value=LivePlayer(self.event)), patch.object(session, "read_json", replaced):
            self.assertEqual(session.status(self.root), self.event)
        self.assertEqual(session.status(self.root), new)

    def test_failure_remains_visible_if_both_storage_paths_are_unwritable(self) -> None:
        self.path.write_bytes(b"{")
        output = io.StringIO()
        with (patch.object(session, "connect_player", return_value=LivePlayer(self.event)),
              patch.object(session, "atomic_json", side_effect=PermissionError("fixture")),
              patch.object(os, "pwrite", side_effect=OSError("no space")),
              patch.object(sys, "stdin", io.StringIO("{}")), patch.object(sys, "stdout", output)):
            self.assertEqual(application.main(["status", "--state-dir", str(self.root), "--bundle-root", str(ROOT)]), 1)
        raw: object = json.loads(output.getvalue())
        expected = dict(self.event, recorded=False)
        self.assertEqual(session.require_object(raw), expected)
        self.assertEqual(self.path.read_bytes(), b"{")

    def test_aborted_unreadable_event_is_not_acknowledged(self) -> None:
        self.path.write_bytes(b"{")
        with (patch.object(session, "connect_player", return_value=LivePlayer(self.event)),
              patch.object(session, "atomic_json", side_effect=PermissionError("fixture")),
              patch.object(sys, "stdin", io.StringIO("{}")), patch.object(sys, "stdout", BrokenOutput())):
            with self.assertRaises(BrokenPipeError):
                application.main(["status", "--state-dir", str(self.root), "--bundle-root", str(ROOT)])
        with patch.object(session, "connect_player", return_value=LivePlayer(self.event)):
            self.assertEqual(session.status(self.root), self.event)

    def test_denied_legacy_metadata_does_not_block_a_current_record(self) -> None:
        legacy = self.root / "event.json"
        session.atomic_json(self.path, self.event)
        lstat = Path.lstat

        def denied(path: Path) -> os.stat_result:
            if path == legacy:
                raise PermissionError("fixture")
            return lstat(path)

        with patch.object(Path, "lstat", denied):
            self.assertEqual(session.status(self.root), self.event)

    def test_failed_unlink_after_flush_uses_the_locked_receipt(self) -> None:
        session.atomic_json(self.path, self.event)
        with (patch.object(session, "connect_player", return_value=LivePlayer(self.event)),
              patch.object(Path, "unlink", side_effect=PermissionError("fixture"))):
            self.assertEqual(session.status(self.root), self.event)
            self.assertEqual(session.status(self.root)["status"], "idle")
        self.assertEqual(session.status(self.root)["status"], "idle")
        self.assertFalse(self.path.exists())

    def test_replacement_at_the_end_of_a_repair_is_not_acknowledged(self) -> None:
        self.path.write_bytes(b"{")
        new = dict(self.event, failure_id=self.owner + "-2")
        write = session.atomic_json

        def replace(path: Path, event: dict[str, object]) -> None:
            write(path, event)
            write(path, new)

        with patch.object(session, "atomic_json", replace), patch.object(session, "connect_player", return_value=LivePlayer(self.event)):
            self.assertEqual(session.status(self.root), self.event)
        self.assertEqual(session.status(self.root), new)

    def test_receipt_confirmation_failure_preserves_the_original_for_retry(self) -> None:
        self.path.write_bytes(b"{")
        original = os.pwrite

        def reserve_only(fd: int, data: bytes, offset: int) -> int:
            if data == b"+":
                raise OSError("no space")
            return original(fd, data, offset)

        with (patch.object(session, "connect_player", return_value=LivePlayer(self.event)),
              patch.object(session, "atomic_json", side_effect=PermissionError("fixture"))):
            with patch.object(os, "pwrite", reserve_only):
                result = session.status(self.root)
                self.assertEqual(result["failure_id"], self.event["failure_id"])
                self.assertIs(result.get("recorded"), False)
            self.assertEqual(self.path.read_bytes(), b"{")
            self.assertEqual(session.status(self.root), self.event)
            self.assertEqual(session.status(self.root)["status"], "idle")
