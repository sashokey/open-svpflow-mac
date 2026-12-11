from fractions import Fraction
import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import MagicMock, Mock, patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "player"))
import settings_api
import streaming
from stream_process import watch_later_file


class StreamLifecycleTests(unittest.TestCase):
    def setUp(self):
        self.root = Path(self.enterContext(TemporaryDirectory()))
        self.watch_later = {"save": True, "resume": True, "directory": str(self.root / "watch_later"),
                            "options": ["start", "aid", "sid"]}
        self.saved = watch_later_file(self.watch_later, "/film.mkv")
        self.clock = self.enterContext(patch("streaming.time.monotonic", return_value=100))
        self.enterContext(patch("streaming.runtime_environment", return_value={}))
        self.enterContext(patch("policy.plugin_paths", return_value=(ROOT / "lib/libsvpflow1_vs.dylib",)))
        self.enterContext(patch("streaming.require_graph_output"))
        self.assertion = self.enterContext(patch("streaming.subprocess.Popen")).return_value
        self.assertion.poll.return_value = None
        self.kodi = self.enterContext(patch("streaming.KodiClient")).return_value
        self.kodi.player_for.return_value = 1
        self.kodi.playback.return_value = 42.5
        self.kodi.response_ms = 8
        self.server = self.enterContext(patch("streaming.MediaServer")).return_value
        self.server.start.return_value = "http://127.0.0.1:1234/index.m3u8"
        self.server.publish.return_value = ("http://mac/film.strm", "http://mac/index.m3u8")
        self.server.playlist_status.return_value = (45, False)
        self.server.delivery_mbps.return_value = 5
        self.pipeline = Mock(rate=Fraction(60), finished=False, exited=False)
        self.pipeline.connect_player.return_value.get.side_effect = {
            "media-title": "Film", "duration": 120,
            "track-list": [{"type": "audio", "id": 2, "selected": True},
                           {"type": "sub", "id": 3, "selected": True}],
        }.get
        self.spawn = self.enterContext(patch("streaming.StreamPipeline", return_value=self.pipeline))
        startup = {"state": self.root, "resources": ROOT, "runtime": {"mpv": "mpv", "vsscript": None},
                   "profile": settings_api.STREAM_DEFAULTS, "files": ["/film.mkv", "/next.mkv"],
                   "watch_later": self.watch_later}
        self.stream = streaming.StreamSession(self.root, startup)
        self.stream.poll()
        self.stream.poll()
        self.spawn.return_value = Mock(rate=Fraction(60), finished=False, exited=False)
        self.spawn.return_value.connect_player.return_value = None

    def test_failed_movie_replacement_keeps_the_current_movie_and_watch_later_owner(self):
        before = self.stream.snapshot()
        with patch("streaming.StreamPipeline", side_effect=OSError("mpv unavailable")):
            with self.assertRaisesRegex(OSError, "mpv unavailable"):
                self.stream.replace_movies(["/other.mkv", "/last.mkv"])
        self.assertEqual(self.stream.snapshot(), before)
        self.assertFalse(self.saved.exists())
        self.kodi.playback.return_value = 45
        self.stream.request_control({"action": "stop"})
        self.assertEqual(self.saved.read_text(), "start=45.000000\naid=2\nsid=3\n")
        self.assertFalse(watch_later_file(self.watch_later, "/other.mkv").exists())

    def test_failed_movie_replacement_preserves_the_next_movie(self):
        with patch("streaming.StreamPipeline", side_effect=OSError("mpv unavailable")):
            with self.assertRaises(OSError):
                self.stream.replace_movies(["/other.mkv", "/last.mkv"])
        self.pipeline.finished = True
        self.server.playlist_status.return_value = (120, True)
        self.kodi.playback.return_value = 120
        self.stream.refresh_playback(force=True)
        self.kodi.player_for.return_value = None
        self.stream.refresh_playback(force=True)
        self.clock.return_value += 2
        self.stream.poll()
        self.assertEqual(self.spawn.call_args.args[0][-1], "/next.mkv")

    def test_failed_confirmation_can_retry_the_same_pending_open(self):
        pending = self.stream.request_open({"action": "auto", "preference": "ask", "ask_id": None,
                                            "files": ["/other.mkv"]})
        request = {"action": "replace", "files": [], "ask_id": pending["ask_id"]}
        with patch("streaming.StreamPipeline", side_effect=OSError("mpv unavailable")):
            with self.assertRaises(OSError):
                self.stream.request_open(request)
        self.assertEqual(self.stream.snapshot(), pending)
        result = self.stream.request_open(request)
        self.assertEqual(result["playback"]["title"], "other.mkv")
        self.assertNotIn("ask_id", result)

    def test_failed_track_changes_do_not_affect_later_seeks_or_saved_choices(self):
        subtitle = self.root / "extra.srt"
        subtitle.touch()
        with patch("streaming.StreamPipeline", side_effect=OSError("mpv unavailable")):
            for action, value in (("audio", 1), ("subtitle", "no"), ("add-subtitle", str(subtitle))):
                with self.subTest(action=action):
                    with self.assertRaises(OSError):
                        self.stream.request_control({"action": action, "value": value})
                    self.stream.save_watch_later()
                    self.assertEqual(self.saved.read_text(), "start=42.500000\naid=2\nsid=3\n")
        self.stream.request_control({"action": "seek", "value": 20})
        argv = self.spawn.call_args.args[0]
        self.assertIn("--aid=2", argv)
        self.assertIn("--sid=3", argv)
        self.assertFalse(any(arg.startswith("--sub-file=") for arg in argv))

    def test_failed_watch_later_write_retires_only_the_candidate(self):
        candidate = Mock()
        self.spawn.return_value = candidate
        with patch("streaming.write_watch_later", side_effect=OSError("disk full")):
            with self.assertRaisesRegex(OSError, "disk full"):
                self.stream.replace_movies(["/other.mkv"])
        candidate.close.assert_called_once()
        self.pipeline.close.assert_not_called()
        self.assertEqual(self.stream.snapshot()["playback"]["title"], "Film")
        self.assertEqual(self.server.retain.call_args.args, ("g1", "g1"))

    def test_reopening_the_same_movie_resumes_from_the_latest_position(self):
        self.stream.replace_movies(["/film.mkv"])
        argv = self.spawn.call_args.args[0]
        directory = next(arg.split("=", 1)[1] for arg in argv if arg.startswith("--watch-later-dir="))
        self.assertEqual((Path(directory) / self.saved.name).read_text(), "start=42.500000\naid=2\nsid=3\n")
        self.assertEqual(self.saved.read_text(), "start=42.500000\naid=2\nsid=3\n")

    def test_paused_track_changes_apply_at_resume(self):
        self.stream.request_control({"action": "pause", "value": True})
        subtitle = self.root / "extra.srt"
        subtitle.touch()
        for action, value in (("add-subtitle", str(subtitle)), ("add-subtitle", str(subtitle)),
                              ("audio", 1), ("subtitle", "no")):
            result = self.stream.request_control({"action": action, "value": value})
        self.assertFalse(any(track["selected"] for track in result["playback"]["tracks"]))
        self.assertEqual(self.spawn.call_count, 1)
        self.stream.request_control({"action": "pause", "value": False})
        argv = self.spawn.call_args.args[0]
        self.assertIn("--aid=1", argv)
        self.assertIn("--sid=no", argv)
        self.assertEqual(argv.count("--sub-file=" + str(subtitle.resolve())), 1)

    def test_only_continuous_loss_of_playback_for_fifteen_seconds_ends_the_stream(self):
        self.kodi.player_for.side_effect = RuntimeError("offline")
        self.clock.return_value = 101
        self.stream.poll()
        self.clock.return_value = 115
        self.stream.poll()
        self.assertFalse(self.stream.stop.is_set())
        self.assertion.terminate.assert_not_called()
        self.kodi.player_for.side_effect = None
        self.kodi.playback.return_value = 58
        self.clock.return_value = 116
        self.stream.poll()
        self.assertEqual(self.stream.snapshot()["playback"]["position"], 58)
        self.kodi.playback.side_effect = RuntimeError("no response")
        self.clock.return_value = 117
        self.stream.poll()
        self.clock.return_value = 131.5
        self.stream.poll()
        self.assertFalse(self.saved.exists())
        self.clock.return_value = 132
        with self.assertRaisesRegex(RuntimeError, "Kodi.*15 seconds"):
            self.stream.poll()
        self.assertTrue(self.stream.stop.is_set())
        self.assertEqual(self.saved.read_text(), "start=58.000000\naid=2\nsid=3\n")

    def test_disconnect_during_control_request_reports_failure_and_releases_resources(self):
        self.kodi.player_for.side_effect = RuntimeError("offline")
        self.clock.return_value = 101
        self.stream.poll()
        self.clock.return_value = 115.9
        directory = self.root / "stream"
        directory.mkdir()
        (directory / "startup.json").write_text(json.dumps({"state": str(self.root), "token": "test"}))
        with (patch("streaming.StreamSession", return_value=self.stream),
              patch("streaming.signal.signal"), patch("streaming.socket.socket") as socket):
            server = socket.return_value.__enter__.return_value
            connection = MagicMock()
            handle = connection.makefile.return_value.__enter__.return_value
            handle.readline.return_value = b'{"token":"test","command":"control","payload":{"action":"audio","value":2}}'

            def accept():
                if self.clock.return_value >= 116:
                    self.fail("Server kept accepting requests after Kodi timed out")
                self.clock.return_value = 116
                return connection, None

            server.accept.side_effect = accept
            streaming.serve(directory)
        failure = streaming.stream_failure(self.root)
        self.assertRegex(failure["message"], "Kodi.*15 seconds")
        self.assertEqual(json.loads(connection.sendall.call_args.args[0]), failure)
        self.assertEqual(self.saved.read_text(), "start=42.500000\naid=2\nsid=3\n")
        self.assertion.terminate.assert_called_once()
        self.pipeline.close.assert_called_once()
        self.server.close.assert_called_once()
