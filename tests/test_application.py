import importlib.util
import io
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "player"))
try:
    import application
except ImportError:
    application = None

class ApplicationTests(unittest.TestCase):
    def setUp(self):
        self.assertIsNotNone(application, "The application JSON entry point is missing")
        self.directory = tempfile.TemporaryDirectory()
        self.root = Path(self.directory.name).resolve()
        self.addCleanup(self.directory.cleanup)

    def call(self, command, value):
        output = io.StringIO()
        with patch.object(sys, "stdin", io.StringIO(json.dumps(value))), patch.object(sys, "stdout", output):
            result = application.main([command, "--state-dir", str(self.root / "state"), "--bundle-root", str(ROOT)])
        lines = output.getvalue().splitlines()
        self.assertEqual(len(lines), 1)
        return result, json.loads(lines[0])

    def test_saved_settings_discard_retired_output_and_preserve_local_options(self):
        state = self.root / "state"
        state.mkdir(mode=0o700)
        path = state / "settings.json"
        previous = {"schema": 2, "stream": {"output": "obsolete"},
                    "playback": {"rate": "fixed", "fps": "72"},
                    "interpolation": {"native": {"analyse": {"exact": False, "fast": 2}}}}
        path.write_text(json.dumps(previous))
        code, result = self.call("settings-get", {})
        self.assertEqual(code, 0, result)
        document = result["document"]
        self.assertEqual(document["playback"], previous["playback"])
        self.assertEqual(document["interpolation"]["native"]["analyse"], {"exact": False, "fast": 2})
        self.assertNotIn("stream", document)
        self.assertEqual(json.loads(path.read_text()), previous)
        code, saved = self.call("settings-save", {"document": document})
        self.assertEqual(code, 0, saved)
        self.assertEqual(json.loads(path.read_text()), document)

    def test_descriptors_offer_only_local_playback_options(self):
        _, result = self.call("describe", {})
        schema = result["description"]
        self.assertEqual(set(schema["defaults"]), {"schema", "preferences", "playback", "interpolation"})
        self.assertEqual([field["path"] for field in schema["fields"] if field["group"] == "Playback"],
                         ["playback.rate", "playback.fps", "playback.exact", "playback.fast_level"])

    def test_invalid_request_returns_one_json_error_without_starting_player(self):
        code, result = self.call("open", {"files": [str(self.root / "missing.mkv")]})
        self.assertNotEqual(code, 0)
        self.assertFalse(result["ok"])
        self.assertIn("readable", result["message"])
        self.assertFalse((self.root / "state" / "session.json").exists())

    def test_answer_acknowledges_only_the_identified_question(self):
        sent = []

        class Player:
            closed = False

            def command(self, command, timeout):
                sent.append(json.loads(command[2]))

            def get(self, name):
                return {"id": sent[0]["id"], "result": {"ok": True, "status": "queued"}}

            def close(self):
                pass

        with patch.object(application.session, "connect_player", return_value=Player()):
            code, result = self.call("open", {"action": "append", "ask_id": "current-question"})
        self.assertEqual(code, 0)
        self.assertEqual(result["status"], "queued")
        self.assertEqual(sent[0]["ask_id"], "current-question")
        self.assertEqual(sent[0]["files"], [])

    def test_stale_question_cannot_start_a_new_player(self):
        with patch.object(application.session, "start_player") as start:
            code, result = self.call("open", {"action": "replace", "ask_id": "old-question"})
        self.assertEqual(code, 0)
        self.assertEqual(result["status"], "idle")
        start.assert_not_called()

    def test_cancel_answers_idle_when_the_player_exits_without_replying(self):
        class Player:
            closed = False

            def command(self, command, timeout):
                self.closed = True

            def close(self):
                pass

        with patch.object(application.session, "connect_player", return_value=Player()):
            code, result = self.call("open", {"action": "cancel", "ask_id": "current-question"})
        self.assertEqual(code, 0)
        self.assertEqual(result["status"], "idle")

    def test_save_identifies_invalid_rate_field_without_committing_it(self):
        for fps in ("", "0", "bogus", 120):
            with self.subTest(fps=fps):
                document = {"schema": 2, "playback": {"fps": fps}}
                code, response = self.call("settings-save", {"document": document})
                self.assertEqual(code, 1)
                self.assertEqual(response.get("field"), "playback.fps")
                self.assertFalse((self.root / "state/settings.json").exists())

    def test_idle_status_does_not_start_a_session(self):
        code, result = self.call("status", {})
        self.assertEqual(code, 0)
        self.assertEqual(result["status"], "idle")
        self.assertFalse((self.root / "state" / "session.json").exists())

    def test_unrecognized_request_fields_are_rejected(self):
        code, result = self.call("open", {"files": [], "shell": "touch bad"})
        self.assertNotEqual(code, 0)
        self.assertFalse(result["ok"])
        self.assertFalse((self.root / "bad").exists())

    def test_settings_contract_round_trips_without_starting_playback(self):
        code, description = self.call("describe", {})
        self.assertEqual(code, 0)
        self.assertEqual(description["description"]["schema"], 2)
        code, initial = self.call("settings-get", {})
        self.assertEqual(code, 0)
        document = initial["document"]
        document["preferences"]["after_start"] = "menu_bar"
        document["playback"]["rate"] = "monitor_half"
        code, saved = self.call("settings-save", {"document": document})
        self.assertEqual(code, 0)
        code, loaded = self.call("settings-get", {})
        self.assertEqual(code, 0)
        self.assertEqual(loaded["document"], saved["document"])
        self.assertEqual(loaded["document"]["preferences"]["after_start"], "menu_bar")
        self.assertFalse((self.root / "state" / "session.json").exists())

    def test_invalid_open_action_cannot_start_the_worker(self):
        movie = self.root / "valid.mkv"
        movie.write_bytes(b"fixture")
        with patch.object(application.session.subprocess, "Popen") as process:
            code, result = self.call("open", {"files": [str(movie)], "action": "execute"})
        self.assertNotEqual(code, 0)
        self.assertIn("action", result["message"])
        process.assert_not_called()

if __name__ == "__main__":
    unittest.main()
