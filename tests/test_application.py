import io
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from typing import override
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "player"))
import application
import session


class ApplicationTests(unittest.TestCase):
    @override
    def setUp(self) -> None:
        self.assertEqual(Path(application.__file__).resolve(), ROOT / "player/application.py")
        self.directory = tempfile.TemporaryDirectory()
        self.root = Path(self.directory.name).resolve()
        self.addCleanup(self.directory.cleanup)

    def call(self, command: str, value: dict[str, object]) -> tuple[int, dict[str, object]]:
        output = io.StringIO()
        with patch.object(sys, "stdin", io.StringIO(json.dumps(value))), patch.object(sys, "stdout", output):
            result = application.main([command, "--state-dir", str(self.root / "state"), "--bundle-root", str(ROOT)])
        lines = output.getvalue().splitlines()
        self.assertEqual(len(lines), 1)
        response: object = json.loads(lines[0])
        return result, session.require_object(response)

    def test_saved_settings_discard_retired_output_and_preserve_local_options(self) -> None:
        state = self.root / "state"
        state.mkdir(mode=0o700)
        path = state / "settings.json"
        previous = {"schema": 2, "stream": {"output": "obsolete"},
                    "playback": {"rate": "fixed", "fps": "72"},
                    "interpolation": {"native": {"analyse": {"exact": False, "fast": 2}}}}
        path.write_text(json.dumps(previous))
        code, result = self.call("settings-get", {})
        self.assertEqual(code, 0, result)
        document = session.require_object(result["document"])
        self.assertEqual(document["playback"], previous["playback"])
        interpolation = session.require_object(document["interpolation"])
        native = session.require_object(interpolation["native"])
        expected = {"exact": False, "fast": 2}
        self.assertEqual(native["analyse"], expected)
        self.assertNotIn("stream", document)
        self.assertEqual(session.read_json(path), previous)
        code, saved = self.call("settings-save", {"document": document})
        self.assertEqual(code, 0, saved)
        self.assertEqual(session.read_json(path), document)

    def test_descriptors_offer_only_local_playback_options(self) -> None:
        _, result = self.call("describe", {})
        schema = session.require_object(result["description"])
        defaults = {"schema", "preferences", "playback", "interpolation"}
        actual_defaults = set(session.require_object(schema["defaults"]))
        self.assertEqual(actual_defaults, defaults)
        fields = [session.require_object(field) for field in session.require_array(schema["fields"])]
        paths = [field["path"] for field in fields if field["group"] == "Playback"]
        expected = ["playback.rate", "playback.fps", "playback.exact", "playback.fast_level"]
        self.assertEqual(paths, expected)

    def test_invalid_request_returns_one_json_error_without_starting_player(self) -> None:
        code, result = self.call("open", {"files": [str(self.root / "missing.mkv")]})
        self.assertNotEqual(code, 0)
        self.assertFalse(result["ok"])
        message = result["message"]
        if not isinstance(message, str):
            self.fail("Missing application error message")
        self.assertIn("readable", message)
        self.assertFalse((self.root / "state" / "session.json").exists())

    def test_answer_acknowledges_only_the_identified_question(self) -> None:
        sent: list[dict[str, object]] = []

        class Player:
            closed = False
            identity = None

            def command(self, command: list[str], timeout: float) -> None:
                raw: object = json.loads(command[2])
                sent.append(session.require_object(raw))

            def get(self, name: str) -> object:
                return {"id": sent[0]["id"], "result": {"ok": True, "status": "queued"}}

            def close(self) -> None:
                pass

        with patch.object(session, "connect_player", return_value=Player()):
            code, result = self.call("open", {"action": "append", "ask_id": "current-question"})
        self.assertEqual(code, 0)
        self.assertEqual(result["status"], "queued")
        self.assertEqual(sent[0]["ask_id"], "current-question")
        self.assertFalse(session.require_array(sent[0]["files"]))

    def test_stale_question_cannot_start_a_new_player(self) -> None:
        with patch.object(session, "start_player") as start:
            code, result = self.call("open", {"action": "replace", "ask_id": "old-question"})
        self.assertEqual(code, 0)
        self.assertEqual(result["status"], "idle")
        start.assert_not_called()

    def test_an_unidentified_cancel_cannot_reach_the_player(self) -> None:
        for request in ({"action": "cancel"}, {"action": "cancel", "ask_id": ""},
                        {"action": "cancel", "ask_id": "bad\0id"}):
            with (self.subTest(request=request), patch.object(session, "connect_player", return_value=None) as connect,
                  patch.object(session, "start_player") as start):
                code, result = self.call("open", dict(request))
                self.assertEqual(code, 1)
                self.assertIs(result["ok"], False)
                self.assertEqual(result["message"], "Invalid playback question")
                connect.assert_not_called()
                start.assert_not_called()

    def test_cancel_answers_idle_when_the_player_exits_without_replying(self) -> None:
        class Player:
            closed = False
            identity = None

            def command(self, command: list[str], timeout: float) -> None:
                self.closed = True

            def close(self) -> None:
                pass

        with patch.object(session, "connect_player", return_value=Player()):
            code, result = self.call("open", {"action": "cancel", "ask_id": "current-question"})
        self.assertEqual(code, 0)
        self.assertEqual(result["status"], "idle")

    def test_save_identifies_invalid_rate_field_without_committing_it(self) -> None:
        for fps in ("", "0", "bogus", 120):
            with self.subTest(fps=fps):
                document = {"schema": 2, "playback": {"fps": fps}}
                code, response = self.call("settings-save", {"document": document})
                self.assertEqual(code, 1)
                self.assertEqual(response.get("field"), "playback.fps")
                self.assertFalse((self.root / "state/settings.json").exists())

    def test_fixed_rate_errors_explain_the_rejection_and_preserve_the_last_save(self) -> None:
        def save(rate: object) -> tuple[int, dict[str, object]]:
            return self.call("settings-save", {"document": {"schema": 2, "playback": {"rate": "fixed", "fps": rate}}})

        self.assertEqual(save("60000/1001")[0], 0)
        path = self.root / "state/settings.json"
        original = path.read_bytes()
        invalid = "Enter a positive target frame rate as a number or fraction."
        limit = "The target frame rate exceeds native timing limits."
        stored = "The fixed frame rate must be stored as text."
        for value, expected in (("", invalid), ("bad", invalid), ("1/0", invalid), ("-1", invalid), ("0", invalid),
                                ("2147483648", limit), ("1/2147483648", limit), (60, stored), (None, stored)):
            with self.subTest(value=value):
                code, response = save(value)
                self.assertEqual(code, 1)
                self.assertIs(response["ok"], False)
                self.assertEqual(response["field"], "playback.fps")
                self.assertEqual(response["message"], expected)
                self.assertEqual(path.read_bytes(), original)
        self.assertEqual(save("59.94")[0], 0)
        self.assertEqual(session.require_object(session.read_json(path)["playback"])["fps"], "59.94")

    def test_idle_status_does_not_start_a_session(self) -> None:
        code, result = self.call("status", {})
        self.assertEqual(code, 0)
        self.assertEqual(result["status"], "idle")
        self.assertFalse((self.root / "state" / "session.json").exists())

    def test_status_poll_does_not_load_the_settings_schema(self) -> None:
        player = self.root / "player"
        player.mkdir()
        for module in ("application.py", "session.py", "playback_events.py"):
            shutil.copyfile(ROOT / "player" / module, player / module)
        result = subprocess.run(
            [sys.executable, "-B", "-Werror", player / "application.py", "status",
             "--state-dir", self.root / "state", "--bundle-root", self.root],
            input="{}", capture_output=True, text=True, timeout=10,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        response: object = json.loads(result.stdout)
        self.assertTrue(session.require_object(response) == {"ok": True, "status": "idle"})
        self.assertFalse((self.root / "state" / "session.json").exists())

    def test_unrecognized_request_fields_are_rejected(self) -> None:
        code, result = self.call("open", {"files": [], "shell": "touch bad"})
        self.assertNotEqual(code, 0)
        self.assertFalse(result["ok"])
        self.assertFalse((self.root / "bad").exists())

    def test_settings_contract_round_trips_without_starting_playback(self) -> None:
        code, description = self.call("describe", {})
        self.assertEqual(code, 0)
        self.assertEqual(session.require_object(description["description"])["schema"], 2)
        code, initial = self.call("settings-get", {})
        self.assertEqual(code, 0)
        document = session.require_object(initial["document"])
        session.require_object(document["preferences"])["after_start"] = "menu_bar"
        session.require_object(document["playback"])["rate"] = "monitor_half"
        code, saved = self.call("settings-save", {"document": document})
        self.assertEqual(code, 0)
        code, loaded = self.call("settings-get", {})
        self.assertEqual(code, 0)
        self.assertEqual(loaded["document"], saved["document"])
        loaded_document = session.require_object(loaded["document"])
        self.assertEqual(session.require_object(loaded_document["preferences"])["after_start"], "menu_bar")
        self.assertFalse((self.root / "state" / "session.json").exists())

    def test_invalid_open_action_cannot_start_the_worker(self) -> None:
        movie = self.root / "valid.mkv"
        movie.write_bytes(b"fixture")
        with patch.object(subprocess, "Popen") as process:
            code, result = self.call("open", {"files": [str(movie)], "action": "execute"})
        self.assertNotEqual(code, 0)
        message = result["message"]
        if not isinstance(message, str):
            self.fail("Missing application error message")
        self.assertIn("action", message)
        process.assert_not_called()

if __name__ == "__main__":
    unittest.main()
