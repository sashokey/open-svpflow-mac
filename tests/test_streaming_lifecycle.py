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
from kodi import KodiClient
from stream_process import MuxedPipeline, StreamPipeline, watch_later_file


class MuxedPipelineTests(unittest.TestCase):
    def test_normal_exit_waits_for_both_processes(self):
        pipeline = MuxedPipeline.__new__(MuxedPipeline)
        pipeline.source = Mock()
        pipeline.muxer = Mock()
        for encoder, muxer, exited, finished in ((None, 0, False, False), (0, None, False, False),
                                                 (1, None, True, False), (None, 1, True, False),
                                                 (0, 0, True, True)):
            with self.subTest(encoder=encoder, muxer=muxer):
                pipeline.source.poll.return_value = encoder
                pipeline.muxer.poll.return_value = muxer
                self.assertEqual(pipeline.exited, exited)
                self.assertEqual(pipeline.finished, finished)


class StreamLifecycleTests(unittest.TestCase):
    def setUp(self):
        self.root = Path(self.enterContext(TemporaryDirectory()))
        self.watch_later = {"save": True, "resume": True, "directory": str(self.root / "watch_later"),
                            "options": ["start", "aid", "sid"]}
        self.saved = watch_later_file(self.watch_later, "/film.mkv")
        self.clock = self.enterContext(patch("streaming.time.monotonic", return_value=100))
        self.enterContext(patch("streaming.runtime_environment", return_value={}))
        self.enterContext(patch("policy.plugin_paths", return_value=(ROOT / "lib/libsvpflow1_vs.dylib",)))
        self.confirm_graph = self.enterContext(patch("streaming.require_graph_output"))
        self.assertion = self.enterContext(patch("streaming.subprocess.Popen")).return_value
        self.assertion.poll.return_value = None
        self.kodi = self.enterContext(patch("streaming.KodiClient")).return_value
        self.kodi.player_for.return_value = 1
        self.kodi.playback.return_value = 42.5
        self.kodi.response_ms = 8
        self.server = self.enterContext(patch("streaming.MediaServer")).return_value
        self.server.start.return_value = "http://127.0.0.1:1234/index.m3u8"
        self.server.publish.side_effect = lambda name: (f"http://mac/{name}/film.strm", f"http://mac/{name}/index.m3u8")
        self.server.playlist_status.return_value = (45, False)
        self.server.delivery_mbps.return_value = 5
        self.pipeline = Mock(rate=Fraction(60), finished=False, exited=False)
        self.pipeline.player_properties.return_value = {
            "media-title": "Film", "duration": 120,
            "track-list": [{"type": "audio", "id": 2, "selected": True},
                           {"type": "sub", "id": 3, "selected": True}],
        }
        self.spawn = self.enterContext(patch("streaming.StreamPipeline", return_value=self.pipeline))
        startup = {"state": self.root, "resources": ROOT, "runtime": {"mpv": "mpv", "vsscript": None},
                   "profile": settings_api.STREAM_DEFAULTS, "files": ["/film.mkv", "/next.mkv"],
                   "watch_later": self.watch_later}
        self.stream = streaming.StreamSession(self.root, startup)
        self.stream.poll()
        self.stream.poll()
        self.spawn.return_value = Mock(rate=Fraction(60), finished=False, exited=False)
        self.spawn.return_value.player_properties.return_value = None

    def test_replacement_waits_for_playback_of_the_new_url(self):
        self.stream.replace_movies(["/other.mkv"])
        self.kodi.player_for.side_effect = lambda urls, **_: 1 if "/g1/" in urls[0] else None
        self.stream.poll()
        self.stream.poll()
        self.assertEqual(self.stream.current.movie.path, "/film.mkv")
        self.pipeline.close.assert_not_called()
        self.assertEqual(self.kodi.open.call_count, 2)
        self.kodi.player_for.side_effect = None
        self.kodi.playback.return_value = 0
        self.clock.return_value += 1
        self.stream.poll()
        self.assertEqual(self.stream.current.movie.path, "/other.mkv")
        self.assertEqual(self.stream.phase, streaming.PlaybackPhase.PLAYING)
        self.pipeline.close.assert_called_once()

    def test_kodi_missing_audio_restarts_at_last_viewer_time_once(self):
        self.pipeline.copying = True
        self.kodi.playback.return_value = None
        self.clock.return_value += 1
        self.stream.poll()
        self.assertEqual(self.stream.sequence, 1)
        self.clock.return_value += 3
        self.stream.poll()
        self.assertEqual(self.stream.sequence, 2)
        self.assertIn("--start=42.5", self.spawn.call_args.args[0])
        self.assertIn("--aid=2", self.spawn.call_args.args[0])
        self.assertEqual(self.stream.current.movie.queue, ["/next.mkv"])
        self.assertFalse(self.stream.stop.is_set())
        self.stream.poll()
        self.clock.return_value += 20
        with self.assertRaisesRegex(RuntimeError, "Kodi did not start"):
            self.stream.poll()
        self.assertEqual(self.stream.sequence, 2)

    def test_initial_start_allows_time_for_aac_after_kodi_timeout(self):
        document = settings_api.default_document()
        document["stream"]["kodi_host"] = "127.0.0.1"
        fixture = self.root / "fixture.mkv"
        fixture.touch()
        directory = self.root / "session"
        directory.mkdir()
        self.assertion.pid = 1
        self.assertion.poll.return_value = None

        def wait_for_kodi(*args, **kwargs):
            elapsed = self.clock.return_value - 100
            return {"ok": True, "status": "started" if elapsed >= 32 else "starting"}

        def advance(seconds):
            self.clock.return_value += 1

        with (patch("streaming.inspect_environment", return_value={"ready": True, "runtime": {"mpv": "mpv"}}),
              patch("streaming.watch_later_preferences", return_value={}),
              patch("streaming.tempfile.mkdtemp", return_value=str(directory)),
              patch("streaming.session.rpc", side_effect=wait_for_kodi),
              patch("streaming.time.sleep", side_effect=advance)):
            result = streaming.open_files(self.root, ROOT, document, {"files": [str(fixture)]}, None)
        self.assertEqual(result["status"], "started")
        self.assertLess(self.clock.return_value, 160)

    def prepare_silent_candidate(self):
        self.stream.request_control({"action": "audio", "value": 1})
        self.spawn.return_value.copying = True
        self.kodi.player_for.side_effect = lambda urls, **_: 2 if self.server.publish("g2")[0] in urls else None
        self.kodi.playback.return_value = None
        self.stream.poll()
        self.spawn.return_value = Mock(rate=Fraction(60), finished=False, exited=False)
        self.clock.return_value += 3
        self.stream.poll()
        self.assertEqual(self.stream.candidate.generation, "g3")

    def test_stop_during_aac_retry_stops_the_silent_player(self):
        self.prepare_silent_candidate()
        self.stream.request_control({"action": "stop"})
        self.stream.close()
        self.kodi.stop.assert_called_once_with(2)
        self.assertEqual(self.saved.read_text(), "start=42.500000\naid=2\nsid=3\n")

    def test_failed_aac_retry_suspends_displaced_viewer(self):
        self.prepare_silent_candidate()
        self.spawn.return_value.exited = True
        self.stream.poll()
        self.assertTrue(self.stream.paused)
        self.assertEqual(self.stream.position, 42.5)
        self.assertFalse(self.stream.stop.is_set())
        self.kodi.stop.assert_called_once_with(2)

    def test_copy_timeout_preserves_the_pending_open_until_aac_is_playing(self):
        request = self.stream.request_open({"action": "auto", "preference": "ask", "ask_id": None,
                                            "files": ["/other.mkv"]})
        self.stream.request_open({"action": "replace", "files": [], "ask_id": request["ask_id"]})
        self.spawn.return_value.copying = True
        self.kodi.player_for.return_value = None
        self.stream.poll()
        self.spawn.return_value = Mock(rate=Fraction(60), finished=False, exited=False)
        self.spawn.return_value.player_properties.return_value = None
        self.clock.return_value += 19
        self.stream.poll()
        self.assertIsNone(self.stream.candidate_error)
        self.assertEqual(self.stream.current.movie.path, "/film.mkv")
        self.assertEqual(self.stream.candidate.ask_id, request["ask_id"])
        self.kodi.player_for.return_value = 1
        self.stream.poll()
        self.assertEqual(self.stream.current.movie.path, "/other.mkv")
        self.assertFalse(self.stream.queue.pending)

    def test_viewer_stop_after_a_missing_audio_sample_does_not_restart_the_movie(self):
        self.pipeline.copying = True
        self.kodi.playback.return_value = None
        self.clock.return_value += 1
        self.stream.poll()
        self.kodi.player_for.return_value = None
        self.clock.return_value += 1
        self.stream.poll()
        self.clock.return_value += 2
        self.stream.poll()
        self.assertTrue(self.stream.stop.is_set())
        self.assertEqual(self.stream.sequence, 1)

    def test_kodi_reports_audio_for_the_matching_playback_clock(self):
        client = object.__new__(KodiClient)
        for audio, expected in (({}, None), (None, None), ({"index": -1}, None), ({"index": 0}, 3.25)):
            def reply(method, params, *, deadline):
                result = {"time": {"hours": 0, "minutes": 0, "seconds": 3, "milliseconds": 250}}
                if "currentaudiostream" in params["properties"]:
                    result["currentaudiostream"] = audio
                return result
            client.call = reply
            with self.subTest(audio=audio):
                self.assertEqual(client.playback(1, require_audio=True), expected)
                self.assertEqual(client.playback(1), 3.25)

    def test_status_is_repeatable_until_the_error_response_is_delivered(self):
        self.stream.replace_movies(["/other.mkv"])
        self.spawn.return_value.exited = True
        self.stream.poll()
        first = self.stream.status()
        self.assertFalse(first["ok"])
        self.assertEqual(self.stream.status(), first)
        self.stream.acknowledge_status(first)
        self.assertTrue(self.stream.status()["ok"])

    def test_observing_status_never_contacts_kodi_or_advances_the_queue(self):
        self.reach_queue_boundary()
        self.clock.return_value += 1
        self.kodi.player_for.reset_mock()
        self.stream.status()
        self.kodi.player_for.assert_not_called()
        self.assertEqual(self.spawn.call_count, 1)

    def test_playback_phase_changes_only_when_the_viewer_is_confirmed(self):
        self.assertEqual(self.stream.phase.name, "PLAYING")
        self.stream.request_control({"action": "pause", "value": True})
        self.assertEqual(self.stream.phase.name, "PAUSED")
        self.stream.request_control({"action": "pause", "value": False})
        self.kodi.player_for.return_value = None
        self.stream.poll()
        self.assertEqual(self.stream.phase.name, "PAUSED")
        self.kodi.player_for.return_value = 1
        self.clock.return_value += 1
        self.stream.poll()
        self.assertEqual(self.stream.phase.name, "PLAYING")

    def test_appending_during_seek_does_not_duplicate_the_file(self):
        self.stream.request_control({"action": "seek", "value": 20})
        self.stream.request_open({"action": "append", "files": ["/last.mkv"], "ask_id": None})
        self.stream.poll()
        self.assertEqual(self.stream.current.movie.queue, ["/next.mkv", "/last.mkv"])

    def test_previous_viewer_keeps_receiving_media_until_handoff(self):
        self.stream.replace_movies(["/other.mkv"])
        self.kodi.player_for.side_effect = lambda urls, **_: 1 if "/g1/" in urls[0] else None
        self.stream.poll()
        self.clock.return_value += 9
        self.kodi.playback.return_value = 51.5
        self.stream.poll()
        self.assertEqual(self.stream.position, 51.5)
        self.server.update_position.assert_called_with("g1", 51.5)
        self.kodi.player_for.side_effect = None
        self.clock.return_value += 1
        self.kodi.playback.return_value = 0
        self.stream.poll()
        self.assertEqual(self.stream.current.movie.path, "/other.mkv")
        self.assertIn("start=51.500000\n", self.saved.read_text())

    def switch_during_clock_read(self, before, after):
        active_url = before

        def reply(method, params=None, *, deadline=None):
            nonlocal active_url
            if method == "Player.Open":
                self.assertEqual(params["item"]["file"], self.server.publish("g2")[0])
                return "OK"
            if method == "Player.GetActivePlayers":
                return [{"type": "video", "playerid": 1}]
            if method == "Player.GetItem":
                return {"item": {"file": active_url}}
            self.assertEqual(method, "Player.GetProperties")
            active_url = after
            return {"time": {"hours": 0, "minutes": 0, "seconds": 0, "milliseconds": 0}}

        client = object.__new__(KodiClient)
        client.response_ms = 1
        client.call = reply
        self.stream.kodi = client
        self.stream.replace_movies(["/other.mkv"])
        self.clock.return_value += 1
        self.stream.poll()

    def test_clock_from_the_new_url_cannot_reset_the_previous_resume_position(self):
        self.switch_during_clock_read(self.stream.urls[0], self.server.publish("g2")[0])
        self.clock.return_value += 1
        self.stream.poll()
        self.assertEqual(self.stream.current.movie.path, "/other.mkv")
        self.assertEqual(self.stream.position, 0)
        self.assertIn("start=42.500000\n", self.saved.read_text())

    def test_clock_from_the_previous_url_cannot_confirm_the_new_movie(self):
        self.switch_during_clock_read(self.server.publish("g2")[0], self.stream.urls[0])
        self.assertEqual(self.stream.current.movie.path, "/film.mkv")
        self.assertIsNotNone(self.stream.candidate)
        self.pipeline.close.assert_not_called()

    def test_ack_without_playback_preserves_question_and_previous_queue(self):
        pending = self.stream.request_open({"action": "auto", "preference": "ask", "ask_id": None,
                                            "files": ["/other.mkv"]})
        request = {"action": "replace", "files": [], "ask_id": pending["ask_id"]}
        self.stream.request_open(request)
        self.kodi.player_for.return_value = None
        self.stream.poll()
        self.clock.return_value += 19
        self.stream.poll()
        self.assertIn("Kodi did not start", self.stream.status()["message"])
        self.clock.return_value += 3
        self.stream.poll()
        self.assertFalse(self.stream.stop.is_set())
        self.assertTrue(self.stream.paused)
        self.assertEqual(self.stream.snapshot()["ask_id"], pending["ask_id"])
        self.assertEqual(self.stream.current.movie.queue, ["/next.mkv"])
        self.spawn.return_value.close.assert_called_once()
        self.kodi.player_for.return_value = 1
        self.stream.request_open(request)
        self.stream.poll()
        self.assertEqual(self.stream.current.movie.path, "/other.mkv")
        self.assertFalse(self.stream.queue.pending)

    def test_playback_continues_until_the_new_playlist_and_graph_are_ready(self):
        self.server.playlist_status.side_effect = {"g1": (45, False), "g2": (1, False)}.__getitem__
        result = self.stream.request_open({"action": "replace", "files": ["/other.mkv"], "ask_id": None})
        self.assertEqual(result["status"], "starting")
        self.assertEqual(result["playback"]["title"], "Film")
        self.kodi.playback.return_value = 44
        self.clock.return_value += 1
        self.stream.poll()
        self.assertEqual(self.stream.snapshot()["playback"]["position"], 44)
        self.assertFalse(self.saved.exists())
        self.pipeline.close.assert_not_called()
        self.assertEqual(self.kodi.open.call_count, 1)
        self.assertEqual(self.confirm_graph.call_count, 1)
        with self.assertRaisesRegex(RuntimeError, "prepar"):
            self.stream.request_control({"action": "seek", "value": 20})
        self.assertEqual(self.spawn.call_count, 2)
        self.server.playlist_status.side_effect = {"g1": (45, False), "g2": (3, False)}.__getitem__
        self.stream.poll()
        self.assertEqual(self.stream.snapshot()["playback"]["title"], "other.mkv")
        self.assertEqual(self.saved.read_text(), "start=44.000000\naid=2\nsid=3\n")
        self.pipeline.close.assert_called_once()
        self.assertEqual(self.kodi.open.call_args.args[0], "http://mac/g2/film.strm")
        self.assertEqual(self.confirm_graph.call_count, 2)

    def test_early_producer_exit_restores_pending_confirmation_and_queue(self):
        pending = self.stream.request_open({"action": "auto", "preference": "ask", "ask_id": None,
                                            "files": ["/other.mkv"]})
        request = {"action": "replace", "files": [], "ask_id": pending["ask_id"]}
        self.assertNotIn("ask_id", self.stream.request_open(request))
        candidate = self.spawn.return_value
        candidate.exited = True
        self.stream.poll()
        failure = self.stream.status()
        self.assertFalse(failure["ok"])
        self.assertIn("mpv stopped", failure["message"])
        self.stream.acknowledge_status(failure)
        self.assertEqual(self.stream.status(), pending)
        self.assertFalse(self.saved.exists())
        self.pipeline.close.assert_not_called()
        candidate.close.assert_called_once()
        self.stream.request_open(dict(request, action="cancel"))
        self.finish_current_movie()
        self.assertEqual(self.spawn.call_args.args[0][-1], "/next.mkv")

    def test_graph_error_discards_the_candidate_and_its_track_selection(self):
        self.stream.request_control({"action": "subtitle", "value": "no"})
        self.confirm_graph.side_effect = RuntimeError("Graph failed")
        self.stream.poll()
        self.assertEqual(self.stream.status()["message"], "Graph failed")
        self.pipeline.close.assert_not_called()
        self.spawn.return_value.close.assert_called_once()
        self.assertEqual(self.kodi.open.call_count, 1)
        self.stream.request_control({"action": "stop"})
        self.assertEqual(self.saved.read_text(), "start=42.500000\naid=2\nsid=3\n")

    def test_candidate_exiting_during_metadata_lookup_does_not_replace_the_viewer(self):
        candidate = self.spawn.return_value

        def disconnected():
            candidate.exited = True
            return None

        candidate.player_properties.side_effect = disconnected
        self.stream.replace_movies(["/other.mkv"])
        self.stream.poll()
        self.assertFalse(self.stream.status()["ok"])
        self.assertFalse(self.saved.exists())
        self.assertEqual(self.kodi.open.call_count, 1)
        self.pipeline.close.assert_not_called()

    def test_candidate_timeout_keeps_a_paused_stream_paused(self):
        self.stream.request_control({"action": "pause", "value": True})
        self.stream.request_control({"action": "pause", "value": False})
        self.server.playlist_status.return_value = (0, False)
        self.clock.return_value += 25
        self.stream.poll()
        self.assertIn("playable HLS segment", self.stream.status()["message"])
        self.assertTrue(self.stream.snapshot()["playback"]["paused"])
        self.spawn.return_value.close.assert_called_once()

    def test_stop_during_buffering_closes_both_producers_and_saves_the_active_movie(self):
        self.stream.replace_movies(["/other.mkv"])
        self.stream.request_control({"action": "stop"})
        self.stream.close()
        self.pipeline.close.assert_called_once()
        self.spawn.return_value.close.assert_called_once()
        self.assertEqual(self.saved.read_text(), "start=42.500000\naid=2\nsid=3\n")
        self.assertEqual(self.kodi.open.call_count, 1)

    def test_paused_seek_is_persisted_on_stop(self):
        self.stream.request_control({"action": "pause", "value": True})
        self.stream.request_control({"action": "seek", "value": 75})
        self.stream.request_control({"action": "stop"})
        self.assertIn("start=75.000000\n", self.saved.read_text())

    def test_return_to_zero_replaces_the_old_resume_position(self):
        self.stream.save_watch_later()
        self.stream.request_control({"action": "seek", "value": 0})
        self.kodi.playback.return_value = 0
        self.stream.poll()
        self.stream.request_control({"action": "stop"})
        self.assertIn("start=0.000000\n", self.saved.read_text())

    def test_failed_seek_saves_only_the_confirmed_position(self):
        self.stream.request_control({"action": "seek", "value": 75})
        self.spawn.return_value.exited = True
        self.stream.poll()
        self.stream.request_control({"action": "stop"})
        self.assertIn("start=42.500000\n", self.saved.read_text())

    def test_new_movie_uses_saved_profile_but_failed_change_does_not_affect_seek(self):
        document = settings_api.default_document()
        document["stream"].update(output="hls", width=1280, height=720, fps="48", video_mbps=17)
        settings_api.save_document(self.root / "settings.json", document)
        self.stream.replace_movies(["/other.mkv"])
        argv = self.spawn.call_args.args[0]
        self.assertTrue(any("pad=1280:720" in arg and "fps=48" in arg for arg in argv))
        self.assertTrue(any(arg.startswith("--ovcopts=b=17000000,") for arg in argv))
        self.spawn.return_value.exited = True
        self.stream.poll()
        self.stream.request_control({"action": "seek", "value": 20})
        argv = self.spawn.call_args.args[0]
        self.assertTrue(any("pad=1920:1080" in arg and "fps=60000/1001" in arg for arg in argv))
        self.assertTrue(any(arg.startswith("--ovcopts=b=10000000,") for arg in argv))

    def test_seek_without_new_metadata_uses_the_requested_position(self):
        self.stream.current.movie.metadata["start"] = 12
        self.kodi.playback.return_value = 0
        self.stream.request_control({"action": "seek", "value": 20})
        self.stream.poll()
        self.assertEqual(self.stream.snapshot()["playback"]["position"], 20)

    def reach_queue_boundary(self):
        self.pipeline.finished = self.pipeline.exited = True
        self.server.playlist_status.return_value = (120, True)
        self.kodi.playback.return_value = 119
        self.stream.refresh_playback(force=True)
        self.kodi.player_for.return_value = None
        self.stream.refresh_playback(force=True)
        self.clock.return_value += 1.4
        self.stream.poll()
        self.clock.return_value += 0.11

    def test_pause_does_not_query_a_missing_viewer_twice(self):
        self.reach_queue_boundary()
        self.kodi.player_for.side_effect = [None, RuntimeError("gone")]
        self.stream.request_control({"action": "pause", "value": True})
        self.stream.poll()
        self.assertTrue(self.stream.paused)
        self.assertEqual(self.spawn.call_count, 1)
        self.kodi.stop.assert_not_called()

    def test_remote_stop_error_does_not_undo_pause_or_start_another_movie(self):
        self.reach_queue_boundary()
        self.kodi.player_for.return_value = 1
        self.kodi.stop.side_effect = RuntimeError("gone")
        with self.assertRaisesRegex(RuntimeError, "gone"):
            self.stream.request_control({"action": "pause", "value": True})
        self.stream.poll()
        self.assertTrue(self.stream.paused)
        self.pipeline.close.assert_called_once()
        self.assertTrue(self.saved.exists())
        self.assertEqual(self.spawn.call_count, 1)

    def test_pause_cannot_trigger_advance_at_the_queue_boundary(self):
        self.reach_queue_boundary()
        self.stream.request_control({"action": "pause", "value": True})
        self.stream.poll()
        self.assertTrue(self.stream.paused)
        self.assertEqual(self.spawn.call_count, 1)
        self.assertEqual(self.stream.current.movie.queue, ["/next.mkv"])

    def test_stop_does_not_start_a_disposable_encoder_at_the_queue_boundary(self):
        self.reach_queue_boundary()
        self.stream.request_control({"action": "stop"})
        self.assertTrue(self.stream.stop.is_set())
        self.assertEqual(self.spawn.call_count, 1)

    def finish_current_movie(self):
        self.pipeline.finished = self.pipeline.exited = True
        self.server.playlist_status.return_value = (120, True)
        self.kodi.playback.return_value = 120
        self.stream.refresh_playback(force=True)
        self.kodi.player_for.return_value = None
        self.stream.refresh_playback(force=True)
        self.clock.return_value += 2
        self.stream.poll()

    def fail_automatic_advance(self):
        self.finish_current_movie()
        self.spawn.return_value.exited = True
        self.stream.poll()
        self.assertFalse(self.stream.status()["ok"])

    def test_failed_automatic_advance_keeps_the_queue_without_retrying_or_preventing_sleep(self):
        self.fail_automatic_advance()
        self.clock.return_value += 2
        self.stream.poll()
        self.assertEqual(self.spawn.call_count, 2)
        self.assertEqual(self.stream.current.movie.queue, ["/next.mkv"])
        self.assertTrue(self.stream.snapshot()["playback"]["paused"])
        self.assertion.terminate.assert_called_once()

    def test_automatic_spawn_failure_is_reported_once_and_preserves_the_queue(self):
        self.spawn.side_effect = OSError("mpv unavailable")
        self.finish_current_movie()
        failure = self.stream.status()
        self.assertEqual(failure["message"], "mpv unavailable")
        self.stream.acknowledge_status(failure)
        self.clock.return_value += 2
        self.stream.poll()
        self.assertTrue(self.stream.status()["ok"])
        self.assertEqual(self.stream.current.movie.queue, ["/next.mkv"])
        self.assertEqual(self.spawn.call_count, 2)

    def test_stop_after_failed_advance_never_recreates_a_completed_resume_marker(self):
        self.fail_automatic_advance()
        self.stream.request_control({"action": "stop"})
        self.assertFalse(self.saved.exists())

    def test_retry_after_failed_advance_plays_the_queued_movie_and_keeps_completion(self):
        self.stream.save_watch_later()
        self.assertTrue(self.saved.exists())
        self.fail_automatic_advance()
        self.assertFalse(self.saved.exists())
        self.spawn.return_value = Mock(rate=Fraction(60), finished=False, exited=False)
        self.spawn.return_value.player_properties.return_value = None
        self.stream.request_control({"action": "pause", "value": False})
        argv = self.spawn.call_args.args[0]
        self.assertEqual(argv[-1], "/next.mkv")
        self.assertFalse(any(arg.startswith("--start=") for arg in argv))
        self.stream.poll()
        self.kodi.player_for.return_value = 1
        self.kodi.playback.return_value = 5
        self.stream.request_control({"action": "stop"})
        self.assertFalse(self.saved.exists())
        self.assertEqual(watch_later_file(self.watch_later, "/next.mkv").read_text(), "start=5.000000\n")

    def test_stop_while_retry_is_pending_keeps_the_previous_movie_complete(self):
        self.fail_automatic_advance()
        self.stream.request_control({"action": "pause", "value": False})
        self.stream.request_control({"action": "stop"})
        self.assertFalse(self.saved.exists())

    def test_explicit_seek_after_failed_advance_replays_the_current_movie(self):
        self.fail_automatic_advance()
        self.stream.request_control({"action": "seek", "value": 20})
        self.stream.request_control({"action": "pause", "value": False})
        argv = self.spawn.call_args.args[0]
        self.assertEqual(argv[-1], "/film.mkv")
        self.assertIn("--start=20", argv)

    def test_manual_stop_near_the_end_preserves_the_last_watched_position(self):
        self.pipeline.finished = self.pipeline.exited = True
        self.server.playlist_status.return_value = (120, True)
        self.kodi.playback.return_value = 119
        self.stream.request_control({"action": "stop"})
        self.assertEqual(self.saved.read_text(), "start=119.000000\naid=2\nsid=3\n")

    def test_unread_candidate_error_does_not_prevent_a_normal_viewer_stop(self):
        self.stream.replace_movies(["/other.mkv"])
        self.spawn.return_value.exited = True
        self.stream.poll()
        self.kodi.player_for.return_value = None
        self.clock.return_value += 1
        self.stream.poll()
        self.clock.return_value += 2
        self.stream.poll()
        self.assertTrue(self.stream.stop.is_set())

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
        self.finish_current_movie()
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
        self.assertNotIn("ask_id", result)
        self.stream.poll()
        self.assertEqual(self.stream.snapshot()["playback"]["title"], "other.mkv")
        self.assertNotIn("ask_id", self.stream.snapshot())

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
        candidate = self.spawn.return_value
        self.stream.replace_movies(["/other.mkv"])
        with patch("stream_state.write_watch_later", side_effect=OSError("disk full")):
            self.stream.poll()
        self.assertEqual(self.stream.status()["message"], "disk full")
        candidate.close.assert_called_once()
        self.pipeline.close.assert_not_called()
        self.assertEqual(self.stream.snapshot()["playback"]["title"], "Film")
        self.assertEqual(self.server.retain.call_args.args, ("g1", "g1"))

    def test_reopening_the_same_movie_resumes_from_the_latest_position(self):
        self.stream.replace_movies(["/film.mkv"])
        argv = self.spawn.call_args.args[0]
        directory = next(arg.split("=", 1)[1] for arg in argv if arg.startswith("--watch-later-dir="))
        self.assertEqual((Path(directory) / self.saved.name).read_text(), "start=42.500000\naid=2\nsid=3\n")
        self.stream.poll()
        self.assertEqual(self.saved.read_text(), "start=42.500000\naid=2\nsid=3\n")

    def test_disabled_watch_later_tracks_survive_resume_seek_and_save(self):
        saved = watch_later_file(self.watch_later, "/restored.mkv")
        saved.parent.mkdir()
        saved.write_text("start=51.000000\naid=no\nsid=no\n")
        client = Mock()
        client.get.side_effect = {
            "options/start": 51, "duration": 120, "options/aid": False, "options/sid": False,
            "track-list": [{"type": "audio", "id": 2, "selected": False},
                           {"type": "sub", "id": 3, "selected": False}],
        }.get
        self.spawn.return_value.player_properties.return_value = client
        self.stream.replace_movies(["/restored.mkv"])
        self.stream.poll()
        self.kodi.playback.return_value = 2
        self.stream.poll()
        self.assertEqual(self.stream.snapshot()["playback"]["position"], 53)
        self.spawn.return_value = Mock(rate=Fraction(60), finished=False, exited=False)
        self.spawn.return_value.player_properties.return_value = None
        self.stream.request_control({"action": "seek", "value": 70})
        tracks = [arg for arg in self.spawn.call_args.args[0] if arg.startswith(("--aid=", "--sid="))]
        self.assertEqual(tracks, ["--aid=no", "--sid=no"])
        self.stream.poll()
        self.kodi.playback.return_value = 1
        self.stream.request_control({"action": "stop"})
        self.assertEqual(saved.read_text(), "start=71.000000\naid=no\nsid=no\n")

    def test_short_resumed_encode_keeps_offset_and_disabled_tracks_after_mpv_exits(self):
        def finish_encode(argv, *, env, **kwargs):
            path = env.get("OPEN_SVPFLOW_STREAM_TRACKS")
            if path:
                Path(path).write_text(json.dumps({"options/start": "118", "duration": 120,
                                                  "options/aid": False, "options/sid": False, "track-list": []}))
            process = Mock()
            process.poll.return_value = 0
            return process

        with patch("streaming.StreamPipeline", StreamPipeline), patch("stream_process.subprocess.Popen", side_effect=finish_encode):
            self.stream.replace_movies(["/short.mkv"])
        self.server.playlist_status.return_value = (2, True)
        self.stream.poll()
        self.kodi.playback.return_value = 1
        self.stream.poll()
        self.assertEqual(self.stream.snapshot()["playback"]["position"], 119)
        self.stream.save_watch_later()
        saved = watch_later_file(self.watch_later, "/short.mkv")
        self.assertEqual(saved.read_text(), "start=119.000000\naid=no\nsid=no\n")
        self.stream.request_control({"action": "seek", "value": 20})
        tracks = [arg for arg in self.spawn.call_args.args[0] if arg.startswith(("--aid=", "--sid="))]
        self.assertEqual(tracks, ["--aid=no", "--sid=no"])

    def test_resume_forwards_the_new_subtitle_path_only_to_its_producer(self):
        self.stream.request_control({"action": "pause", "value": True})
        sub = self.root / "sub.srt"
        sub.touch()
        self.stream.request_control({"action": "add-subtitle", "value": str(sub)})
        self.stream.request_control({"action": "pause", "value": False})
        self.assertEqual(self.spawn.call_args.args[2].get("OPEN_SVPFLOW_SUBTITLE"), str(sub.resolve()))
        self.assertNotIn("OPEN_SVPFLOW_SUBTITLE", self.stream.environment)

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
        self.stream.poll()
        self.pipeline.close.assert_called_once()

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
