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
        for section in ("stream", "playback"):
            for fps in ("", "0", "bogus", 120):
                with self.subTest(section=section, fps=fps):
                    document = {"schema": 2, section: {"fps": fps}}
                    code, response = self.call("settings-save", {"document": document})
                    self.assertEqual(code, 1)
                    self.assertEqual(response.get("field"), section + ".fps")
                    self.assertFalse((self.root / "state/settings.json").exists())

    def test_invalid_kodi_address_reports_its_field_and_never_resolves_it(self):
        for host in ("host:9090", "local server", ".invalid", 42):
            with self.subTest(host=host), patch("kodi.socket.gethostbyname") as resolve:
                document = {"schema": 2, "stream": {"output": "mpv", "kodi_host": host}}
                code, response = self.call("settings-save", {"document": document})
                self.assertEqual(code, 1)
                self.assertEqual(response.get("field"), "stream.kodi_host")
                self.assertFalse((self.root / "state/settings.json").exists())
                resolve.assert_not_called()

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
