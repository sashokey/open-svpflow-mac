from fractions import Fraction
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "player"))
import application
import settings_api
from stream_state import PlaybackPhase, ResumeStore, StreamMovie
from streaming import StreamOutput, StreamSession


class StreamSettingsTests(unittest.TestCase):
    def test_existing_mediamtx_settings_migrate_to_hls_and_keep_the_profile(self):
        stream = settings_api.stream_profile({
            "output": "mediamtx", "url": "rtsp://127.0.0.1:8554/movie", "video_mbps": 17,
        })
        self.assertEqual(stream["output"], "hls")
        self.assertEqual(stream["kodi_host"], "")
        self.assertEqual(stream["video_mbps"], 17)
        self.assertNotIn("url", stream)

    def test_existing_documents_default_to_local_playback(self):
        saved = settings_api.normalize_document({"schema": 2, "playback": {"rate": "fixed", "fps": "144"}})
        self.assertEqual(saved["stream"]["output"], "mpv")
        self.assertIs(saved["stream"].get("match_kodi_display"), False)
        self.assertEqual(settings_api.rate_argument(saved), "144")
        self.assertEqual(saved["stream"]["video_mbps"], 10)
        self.assertEqual(saved["stream"]["fps"], "60000/1001")

    def test_match_kodi_display_is_a_persisted_boolean_stream_setting(self):
        fields = {field["path"]: field for field in settings_api.describe_settings()["fields"]}
        self.assertIn("stream.match_kodi_display", fields)
        field = fields["stream.match_kodi_display"]
        self.assertEqual((field["label"], field["kind"], field["group"]), ("Match Kodi display", "boolean", "Stream"))
        stream = settings_api.normalize_document({"schema": 2, "stream": {"match_kodi_display": True}})["stream"]
        self.assertIs(stream["match_kodi_display"], True)
        with self.assertRaisesRegex(ValueError, "Invalid Kodi display matching setting"):
            settings_api.stream_profile({"match_kodi_display": 1})

    def test_stream_profile_saves_exact_rate_and_independent_bitrate(self):
        saved = settings_api.normalize_document({"schema": 2, "stream": {
            "output": "mediamtx", "width": 1920, "height": 1080, "fps": "120000/2002", "video_mbps": 17,
        }})
        self.assertEqual(saved["stream"]["fps"], "60000/1001")
        self.assertEqual(saved["stream"]["video_mbps"], 17)
        self.assertEqual(settings_api.rate_argument(saved), "auto")

    def test_stream_rejects_invalid_codec_geometry_and_publication_settings(self):
        for profile in ({"width": 1919}, {"fps": "0"}, {"video_mbps": True}, {"kodi_host": "http://localhost/movie"}):
            with self.subTest(profile=profile), self.assertRaises(ValueError):
                settings_api.normalize_document({"schema": 2, "stream": profile})

    def test_application_rejects_unknown_stream_control(self):
        with self.assertRaisesRegex(ValueError, "Unsupported stream control"):
            application.dispatch("stream-control", {"action": "raw-command"}, None, None)


class StreamTransportTests(unittest.TestCase):
    def test_producer_scales_before_svp_and_pads_after_at_stream_rate(self):
        from stream_process import producer_command
        from unittest.mock import patch
        import policy
        root = Path(__file__).resolve().parents[1]
        profile = dict(settings_api.STREAM_DEFAULTS, output="mediamtx")
        with patch.object(policy, "plugin_paths", return_value=(root / "lib" / "libsvpflow1_vs.dylib",)):
            argv = producer_command("mpv", root, root / "lib", settings_api.default_document(), profile,
                                    "/private/tmp/session.sock", "/tmp/Movie.mkv", 32.5, 2, "no", [], attempt=1,
                                    upload_url="http://127.0.0.1:1234/g1/index.m3u8")
        filters = next(arg for arg in argv if arg.startswith("--vf="))
        self.assertLess(filters.index("force_original_aspect_ratio=decrease"), filters.index("vapoursynth"))
        self.assertLess(filters.index("vapoursynth"), filters.index("pad=1920:1080"))
        self.assertIn("fps=60000/1001", filters)
        self.assertIn("--start=32.5", argv)
        self.assertIn("--aid=2", argv)
        self.assertIn("--sid=no", argv)

    def test_each_stream_decoder_references_its_own_graph_report(self):
        import re
        from unittest.mock import patch
        import policy
        from stream_process import producer_command
        root = Path(__file__).resolve().parents[1]
        document = settings_api.default_document()
        profile = document["stream"]
        with patch.object(policy, "plugin_paths", return_value=(root / "lib" / "libsvpflow1_vs.dylib",)):
            argv = producer_command("mpv", root, root / "lib", document, profile, "/private/tmp/session.sock",
                                    "/tmp/Movie.mkv", 32.5, 2, "no", [], attempt=7,
                                    upload_url="http://127.0.0.1:1234/g7/index.m3u8")
        filters = next(arg for arg in argv if arg.startswith("--vf="))
        token = re.search(r":user-data=%[0-9]+%([^,]+),", filters).group(1)
        self.assertEqual(policy.decode_payload(token)["attempt"], 7)

    def test_cfr_frames_do_not_mask_a_missing_or_failed_graph_report(self):
        from tempfile import TemporaryDirectory
        from stream_process import require_graph_output
        rate = Fraction(60000, 1001)
        with TemporaryDirectory() as folder:
            report = Path(folder) / "graph-7.json"
            with self.assertRaisesRegex(RuntimeError, "did not confirm.*frame"):
                require_graph_output(report, rate)
            report.write_text('{"message":"The interpolation filter could not process this video."}')
            with self.assertRaisesRegex(RuntimeError, "could not process this video"):
                require_graph_output(report, rate)
            report.write_text('{"target_fps":25}')
            with self.assertRaisesRegex(RuntimeError, "did not confirm.*frame"):
                require_graph_output(report, rate)
            report.write_text('{"target_fps":59.94005994005994}')
            require_graph_output(report, rate)

    def test_mpv_encodes_video_and_audio_at_the_configured_bitrate(self):
        from unittest.mock import patch
        import policy
        from stream_process import producer_command
        root = Path(__file__).resolve().parents[1]
        document = settings_api.default_document()
        profile = dict(document["stream"], video_mbps=17)
        with patch.object(policy, "plugin_paths", return_value=(root / "lib" / "libsvpflow1_vs.dylib",)):
            argv = producer_command("mpv", root, root / "lib", document, profile,
                                    "/private/tmp/session.sock", "/tmp/Movie.mkv", 32.5, 2, "no", [], attempt=1,
                                    upload_url="http://127.0.0.1:1234/g1/index.m3u8")
        self.assertIn("--o=http://127.0.0.1:1234/g1/index.m3u8", argv)
        self.assertIn("--of=hls", argv)
        self.assertIn("--ovc=h264_videotoolbox", argv)
        self.assertIn("--oac=aac", argv)
        video = next(arg for arg in argv if arg.startswith("--ovcopts="))
        self.assertIn("b=17000000", video)
        self.assertIn("g=60", video)
        self.assertIn("--oacopts=b=160000", argv)
        muxer = next(arg for arg in argv if arg.startswith("--ofopts="))
        self.assertIn("method=PUT", muxer)
        self.assertIn("hls_list_size=12", muxer)
        self.assertIn("hls_time=1", muxer)
        self.assertIn("hls_segment_type=mpegts", muxer)
        self.assertNotIn("temp_file", muxer)


class KodiAddressTests(unittest.TestCase):
    def test_blocks_public_and_special_use_addresses_before_ping(self):
        from unittest.mock import patch
        from kodi import KodiClient

        for host, address in (("8.8.8.8", "8.8.8.8"), ("remote-kodi.local", "1.1.1.1"),
                              ("0.0.0.0", "0.0.0.0"), ("100.64.0.1", "100.64.0.1"),
                              ("224.0.0.1", "224.0.0.1")):
            with (self.subTest(host=host), patch("kodi.socket.gethostbyname", return_value=address),
                  patch.object(KodiClient, "call", return_value="pong") as ping):
                with self.assertRaisesRegex(RuntimeError, "local IPv4 address"):
                    KodiClient(host)
                ping.assert_not_called()

    def test_pings_resolved_private_link_local_and_loopback_addresses(self):
        from unittest.mock import patch
        from kodi import KodiClient

        for address in ("10.0.0.7", "172.31.0.7", "192.168.0.7", "169.254.0.7", "127.0.0.1"):
            with (self.subTest(address=address), patch("kodi.socket.gethostbyname", return_value=address) as resolve,
                  patch.object(KodiClient, "call", return_value="pong") as ping):
                self.assertEqual(KodiClient("kodi.local").host, address)
                resolve.assert_called_once_with("kodi.local")
                ping.assert_called_once_with("JSONRPC.Ping")


class KodiDisplayMatchingTests(unittest.TestCase):
    def start_stream(self, display_reply, *, enabled=True, seek=False):
        from tempfile import TemporaryDirectory
        from unittest.mock import Mock, patch
        import policy
        from streaming import StreamSession

        def kodi_call(method, params=None, *, deadline=None):
            if method == "JSONRPC.Ping":
                return "pong"
            self.assertEqual(method, "XBMC.GetInfoLabels")
            self.assertEqual(params, {"labels": ["System.ScreenMode", "System.ScreenResolution"]})
            if isinstance(display_reply, RuntimeError):
                raise display_reply
            return display_reply

        def make_pipeline(argv, address, environment, profile, report):
            return Mock(rate=Fraction(profile["fps"]), finished=False)

        profile = dict(settings_api.STREAM_DEFAULTS, output="hls", kodi_host="127.0.0.1",
                       width=1280, height=720, fps="50", video_mbps=17, match_kodi_display=enabled)
        root = Path(__file__).resolve().parents[1]
        with TemporaryDirectory() as folder:
            startup = {"state": folder, "resources": root, "runtime": {"mpv": "mpv", "vsscript": None},
                       "profile": profile, "files": ["/movie.mkv"]}
            with (patch("streaming.runtime_environment", return_value={}),
                  patch("streaming.KodiClient.call", side_effect=kodi_call) as request,
                  patch("streaming.MediaServer") as server,
                  patch.object(policy, "plugin_paths", return_value=(root / "lib" / "libsvpflow1_vs.dylib",)),
                  patch("streaming.StreamPipeline", side_effect=make_pipeline) as pipeline):
                server.return_value.start.return_value = "http://127.0.0.1:1234/index.m3u8"
                stream = StreamSession(Path(folder), startup)
                result = stream.request_control({"action": "seek", "value": 20}) if seek else stream.snapshot()
        return result["playback"], profile, [call.args for call in pipeline.call_args_list], request.call_count

    def test_matches_kodi_display_once_and_reuses_the_exact_rate_after_seeking(self):
        playback, manual, pipelines, requests = self.start_stream({
            "System.ScreenMode": "1920x1080 @ 59.940060 - Full Screen",
            "System.ScreenResolution": "1280x720 @ 50 Hz - Full screen",
        }, seek=True)
        self.assertEqual(requests, 2)
        self.assertEqual(len(pipelines), 2)
        self.assertEqual((manual["width"], manual["height"], manual["fps"]), (1280, 720, "50"))
        for argv, _, _, profile, _ in pipelines:
            self.assertEqual((profile["width"], profile["height"], profile["fps"]), (1920, 1080, "60000/1001"))
            self.assertEqual(profile["video_mbps"], 17)
            self.assertTrue(any("pad=1920:1080" in arg and "fps=60000/1001" in arg for arg in argv))
        self.assertEqual(playback["display_match"], {"status": "matched", "width": 1920, "height": 1080})
        self.assertEqual(playback["target_fps"], float(Fraction(60000, 1001)))

    def test_matches_a_localized_resolution_label_when_the_screen_mode_is_unavailable(self):
        playback, _, pipelines, _ = self.start_stream({
            "System.ScreenMode": "Full Screen",
            "System.ScreenResolution": "3840×2160p @ 23,976 Hz - Full screen",
        })
        self.assertEqual(playback.get("display_match"), {"status": "matched", "width": 3840, "height": 2160})
        self.assertEqual(pipelines[0][3]["fps"], "24000/1001")

    def test_rounds_small_display_refresh_errors_at_the_maximum_stream_rate(self):
        playback, _, pipelines, _ = self.start_stream({"System.ScreenMode": "1920x1080 @ 60.000060 Hz"})
        self.assertEqual(playback.get("display_match"), {"status": "matched", "width": 1920, "height": 1080})
        self.assertEqual(pipelines[0][3]["fps"], "60")

    def test_uses_manual_settings_and_reports_an_unavailable_display_mode(self):
        for reply in (RuntimeError("Kodi rejected XBMC.GetInfoLabels"), {"System.ScreenMode": "Full Screen"}):
            with self.subTest(reply=reply):
                playback, manual, pipelines, _ = self.start_stream(reply)
                self.assertEqual(pipelines[0][3], manual)
                self.assertEqual(playback.get("display_match"), {"status": "unavailable"})

    def test_uses_manual_settings_and_reports_an_unsupported_display_mode(self):
        for mode in ("1920x1080 @ 120 Hz", "4096x2160 @ 60 Hz", "1919x1080 @ 60 Hz"):
            with self.subTest(mode=mode):
                playback, manual, pipelines, _ = self.start_stream({"System.ScreenMode": mode})
                self.assertEqual(pipelines[0][3], manual)
                self.assertEqual(playback.get("display_match"), {"status": "unsupported"})

    def test_skips_the_display_query_when_matching_is_off(self):
        playback, manual, pipelines, requests = self.start_stream({}, enabled=False)
        self.assertEqual(requests, 1)
        self.assertEqual(pipelines[0][3], manual)
        self.assertNotIn("display_match", playback)

    def test_partial_kodi_replies_do_not_extend_the_display_lookup_deadline(self):
        from unittest.mock import Mock, patch
        from kodi import KodiClient
        from streaming import resolve_stream_display

        chunk_delay = 0.6
        clock = 0.0
        chunks = iter((b'{"jsonrpc":"2.0","id":1,',
                       b'"result":{"System.ScreenMode":"1920x1080 @ 60 Hz"}}'))
        connection = Mock()
        connection.getsockname.return_value = ("127.0.0.1", 54321)

        def receive(size):
            nonlocal clock
            timeout = connection.settimeout.call_args.args[0]
            clock += min(chunk_delay, timeout)
            if timeout < chunk_delay:
                raise TimeoutError("Timed out receiving from Kodi.")
            return next(chunks)

        connection.recv.side_effect = receive
        kodi = KodiClient.__new__(KodiClient)
        kodi.host = "127.0.0.1"
        manual = dict(settings_api.STREAM_DEFAULTS, output="hls", match_kodi_display=True)
        with (patch("kodi.socket.create_connection") as connect,
              patch("kodi.time.monotonic", side_effect=lambda: clock)):
            connect.return_value.__enter__.return_value = connection
            self.assertEqual(resolve_stream_display(kodi, manual), (manual, {"status": "unavailable"}))
        self.assertLess(clock, 1.2)

    def test_malformed_kodi_error_uses_manual_stream_settings(self):
        from unittest.mock import patch
        from kodi import KodiClient
        from streaming import resolve_stream_display

        kodi = KodiClient.__new__(KodiClient)
        kodi.host = "127.0.0.1"
        manual = dict(settings_api.STREAM_DEFAULTS, output="hls", match_kodi_display=True)
        with patch("kodi.socket.create_connection") as connect:
            connection = connect.return_value.__enter__.return_value
            connection.getsockname.return_value = ("127.0.0.1", 54321)
            connection.recv.return_value = b'{"jsonrpc":"2.0","id":1,"error":null}'
            self.assertEqual(resolve_stream_display(kodi, manual), (manual, {"status": "unavailable"}))


class StreamControlTests(unittest.TestCase):
    def session(self, pipeline, movie=None, generation="g1"):
        stream = StreamSession.__new__(StreamSession)
        stream.current = StreamOutput(movie or StreamMovie("/movie.mkv"), pipeline, generation)
        stream.candidate = None
        stream.candidate_error = None
        stream.phase = PlaybackPhase.PLAYING
        return stream

    def test_seek_validation_rejects_nonfinite_positions_before_ipc(self):
        from streaming import control_request
        for position in (-1, float("nan"), float("inf"), "20"):
            with self.subTest(position=position), self.assertRaisesRegex(ValueError, "Invalid stream position"):
                control_request({"action": "seek", "value": position})

    def test_control_selection_preserves_the_subtitle_off_value(self):
        from streaming import control_request
        self.assertEqual(control_request({"action": "subtitle", "value": "no"}), ("subtitle", "no"))
        with self.assertRaises(ValueError):
            control_request({"action": "audio", "value": "no"})

    def test_seek_starts_a_new_pipeline_at_the_source_position(self):
        from unittest.mock import Mock

        stream = self.session(Mock(rate=Fraction(60)), StreamMovie("/movie.mkv", metadata={"duration": 900}))
        stream.open_pipeline = Mock()
        stream.snapshot = Mock(return_value={"ok": True})
        self.assertEqual(stream.request_control({"action": "seek", "value": 700}), {"ok": True})
        stream.open_pipeline.assert_called_once_with(700)

    def test_paused_hls_resumes_from_source_position_without_native_kodi_pause(self):
        from unittest.mock import Mock

        stream = self.session(Mock(rate=Fraction(60)), StreamMovie("/movie.mkv", metadata={"duration": 900}))
        stream.position = 120
        stream.server = Mock()
        assertion = Mock()
        assertion.poll.return_value = None
        stream.sleep_assertion = assertion
        stream.urls = ("http://mac/g1/open.strm",)
        stream.kodi = Mock()
        stream.kodi.player_for.return_value = 1
        stream.kodi.pause.side_effect = RuntimeError("Kodi rejected Player.PlayPause")
        stream.refresh_playback = Mock()
        stream.save_watch_later = Mock()
        stream.open_pipeline = Mock()
        stream.snapshot = lambda: {"paused": stream.paused, "position": stream.position}

        self.assertEqual(stream.request_control({"action": "pause", "value": True}),
                         {"paused": True, "position": 120})
        stream.kodi.stop.assert_called_once_with(1)
        stream.current.pipeline.close.assert_called_once()
        assertion.terminate.assert_called_once()
        self.assertEqual(stream.request_control({"action": "seek", "value": 700}),
                         {"paused": True, "position": 700})
        stream.open_pipeline.assert_not_called()
        stream.request_control({"action": "pause", "value": False})
        stream.open_pipeline.assert_called_once_with(700)

    def test_new_playlist_opens_after_buffering_and_retires_old_media_after_kodi_reads(self):
        import os
        import subprocess
        from unittest.mock import Mock, patch

        pipeline = Mock(rate=Fraction(60), exited=False)
        pipeline.player_properties.return_value.get.side_effect = lambda name, default=None: {
            "options/start": "600", "duration": 900,
        }.get(name, default)
        stream = self.session(pipeline, StreamMovie("/movies/film.mkv"), generation="g2")
        stream.offset, stream.phase = 600, PlaybackPhase.BUFFERING
        stream.sleep_assertion = None
        stream.viewer_generation = "g1"
        stream.stop = Mock()
        stream.stop.is_set.return_value = False
        stream.server = Mock()
        stream.server.playlist_status.return_value = (3.0, False)
        stream.server.publish.return_value = ("http://mac/g2/open.strm", "http://mac/g2/index.m3u8")
        stream.kodi = Mock()
        stream.refresh_playback = Mock()
        with (patch("streaming.require_graph_output"), patch("streaming.subprocess.Popen") as prevent_sleep):
            stream.poll()
        prevent_sleep.assert_called_once_with(
            ["/usr/bin/caffeinate", "-i", "-w", str(os.getpid())],
            stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        )
        self.assertEqual(stream.phase, PlaybackPhase.OPENING)
        stream.kodi.open.assert_called_once_with("http://mac/g2/open.strm")
        pipeline.player_properties.return_value.command.assert_not_called()
        stream.server.has_reader.return_value = True
        stream.poll()
        stream.server.retain.assert_called_once_with("g2")

    def test_failed_mpv_spawn_keeps_the_existing_pipeline(self):
        from tempfile import TemporaryDirectory
        from unittest.mock import Mock, patch

        with TemporaryDirectory() as folder:
            previous = Mock()
            stream = self.session(previous, StreamMovie("/movie.mkv", subtitle="no"))
            stream.sequence = 1
            stream.directory = stream.state = stream.resources = Path(folder)
            stream.server = Mock()
            stream.viewer_generation = "g1"
            stream.runtime = {"mpv": "mpv"}
            stream.environment = {}
            stream.resume = ResumeStore({})
            with (patch("streaming.load_document", return_value={}),
                  patch("streaming.producer_command", return_value=[]),
                  patch("streaming.StreamPipeline", side_effect=OSError("mpv unavailable"))):
                with self.assertRaisesRegex(OSError, "mpv unavailable"):
                    stream.open_pipeline(22)
            self.assertIs(stream.current.pipeline, previous)
            previous.close.assert_not_called()
            stream.server.retain.assert_called_once_with("g1", "g1")

    def test_completed_short_encode_can_advance_the_queue_without_source_ipc(self):
        import time
        from unittest.mock import Mock

        movie = StreamMovie("/movies/film.mkv", queue=["/movies/next.mkv"])
        stream = self.session(Mock(finished=True), movie)
        stream.urls = ("http://mac/film",)
        stream.current.movie.viewer_position = 1
        stream.position, stream.offset = 1, 0
        stream.next_refresh, stream.missing_since = 0, time.monotonic() - 2
        stream.server = Mock()
        stream.kodi = Mock()
        stream.kodi.player_for.return_value = None
        stream.replace_movies = Mock()
        stream.stop, stream.save_watch_later = Mock(), Mock()
        stream.server.playlist_status.return_value = (1.0, False)
        self.assertFalse(stream.refresh_playback(force=True))
        stream.handle_missing_viewer()
        stream.replace_movies.assert_not_called()
        stream.stop.set.assert_not_called()
        stream.save_watch_later.assert_not_called()
        stream.server.playlist_status.return_value = (1.0, True)
        self.assertFalse(stream.refresh_playback(force=True))
        stream.handle_missing_viewer()
        stream.replace_movies.assert_called_once_with(["/movies/next.mkv"])

    def test_startup_still_times_out_when_kodi_fetches_media_but_never_plays(self):
        from unittest.mock import Mock

        stream = self.session(Mock(exited=False))
        stream.phase, stream.deadline = PlaybackPhase.OPENING, 0
        stream.viewer_generation = "g1"
        stream.server = Mock()
        stream.server.playlist_status.return_value = (3.0, False)
        stream.stop = Mock()
        stream.stop.is_set.return_value = False
        stream.refresh_playback = Mock()
        with self.assertRaisesRegex(RuntimeError, "Kodi did not start playing"):
            stream.poll()

    def test_clean_encoder_exit_allows_the_final_playlist_upload_to_finish(self):
        from unittest.mock import Mock, patch

        stream = self.session(Mock(exited=True, finished=True))
        stream.viewer_generation = "g1"
        stream.stop = Mock()
        stream.stop.is_set.return_value = False
        stream.server = Mock()
        stream.server.playlist_status.return_value = (6, False)
        stream.refresh_playback = Mock()
        with patch("streaming.require_graph_output"), patch("streaming.time.monotonic", return_value=100) as clock:
            stream.poll()
            stream.refresh_playback.assert_called_once()
            clock.return_value = stream.current.final_playlist_deadline + 1
            with self.assertRaisesRegex(RuntimeError, "finish the HLS stream"):
                stream.poll()
            stream.server.playlist_status.return_value = (6.2, True)
            stream.poll()
        self.assertEqual(stream.refresh_playback.call_count, 2)

    def test_expired_local_session_does_not_override_media_output_setting(self):
        from tempfile import TemporaryDirectory
        from unittest.mock import patch
        with TemporaryDirectory() as folder:
            state = Path(folder)
            (state / "settings.json").write_text('{"schema":2,"stream":{"output":"mediamtx"}}')
            (state / "session.json").write_text('{"identity":"expired","socket":"/private/tmp/osvp-missing/mpv.sock"}')
            with patch.object(application.streaming, "open_files", return_value={"output": "hls"}):
                result = application.dispatch("open", {"files": []}, state, state)
            self.assertEqual(result, {"output": "hls"})


class HLSMediaServerTests(unittest.TestCase):
    def test_candidate_uploads_while_the_active_manifest_waits_for_its_segment(self):
        from concurrent.futures import ThreadPoolExecutor, wait
        from http.client import HTTPConnection
        from threading import Event
        from unittest.mock import patch
        from urllib.parse import urlsplit
        from media_server import MediaServer

        server = MediaServer("127.0.0.1", "127.0.0.1", ahead=1)
        self.addCleanup(server.close)
        active_port = urlsplit(server.start("g1")).port
        candidate_port = urlsplit(server.start("g2")).port
        server.store("g1", "index0.ts", b"first")
        first = b"#EXTM3U\n#EXT-X-TARGETDURATION:1\n#EXTINF:1,\nindex0.ts\n"
        server.store("g1", "index.m3u8", first)
        waiting = Event()
        sent = Event()
        wait_for_space = server.wait_for_space

        def observe_wait(media, size):
            waiting.set()
            wait_for_space(media, size)

        def put(port, path, body=b"segment"):
            connection = HTTPConnection("127.0.0.1", port, timeout=3)
            try:
                connection.request("PUT", path, body=body)
                if path.endswith(".m3u8"):
                    sent.set()
                with connection.getresponse() as response:
                    response.read()
                    return response.status
            finally:
                connection.close()

        with patch.object(server, "wait_for_space", side_effect=observe_wait), ThreadPoolExecutor(max_workers=3) as workers:
            active = workers.submit(put, active_port, "/g1/index1.ts")
            try:
                self.assertTrue(waiting.wait(timeout=1))
                manifest = workers.submit(put, active_port, "/g1/index.m3u8", first + b"#EXTINF:1,\nindex1.ts\n")
                self.assertTrue(sent.wait(timeout=1))
                candidate = workers.submit(put, candidate_port, "/g2/index0.ts")
                self.assertIn(candidate, wait([candidate], timeout=1).done)
                self.assertEqual(candidate.result(), 201)
                self.assertFalse(active.done())
                self.assertFalse(wait([manifest], timeout=0.1).done)
            finally:
                server.update_position("g1", 1)
            self.assertEqual(active.result(timeout=1), 201)
            self.assertEqual(manifest.result(timeout=1), 201)
            self.assertEqual(server.playlist_status("g1"), (2, False))

    def test_retiring_one_of_two_producers_frees_capacity_but_keeps_media_readable(self):
        from media_server import MediaServer

        server = MediaServer("127.0.0.1", "127.0.0.1")
        self.addCleanup(server.close)
        server.start("g1")
        server.store("g1", "index0.ts", b"first")
        server.start("g2")
        with self.assertRaises(RuntimeError):
            server.start("g3")
        server.finish_uploads("g1")
        server.start("g3")
        self.assertEqual(server.read_media("g1", "index0.ts"), b"first")

    def test_partial_kodi_download_counts_successful_chunks(self):
        from unittest.mock import Mock
        from media_server import MediaRequest

        request = MediaRequest.__new__(MediaRequest)
        request.server = Mock()
        request.wfile = Mock()
        request.wfile.write.side_effect = [None, TimeoutError()]
        request.send_body("g1", "index0.ts", bytes(192 * 1024))
        request.server.record_delivery.assert_called_once_with("g1", 64 * 1024)

    def test_sliding_playlist_keeps_old_segments_until_they_can_be_evicted(self):
        from unittest.mock import patch
        from media_server import MediaServer

        server = MediaServer("127.0.0.1", "127.0.0.1", max_bytes=12)
        self.addCleanup(server.close)
        server.start("g1")

        def publish(first, last):
            manifest = b"#EXTM3U\n#EXT-X-TARGETDURATION:1\n" + b"".join(
                f"#EXTINF:1,\nindex{index}.ts\n".encode() for index in range(first, last + 1)
            )
            server.store("g1", "index.m3u8", manifest)

        with patch("media_server.time.monotonic", return_value=100) as clock:
            for index in range(3):
                server.store("g1", f"index{index}.ts", b"data")
            publish(0, 1)
            publish(1, 2)
            with self.assertRaises(ValueError):
                publish(0, 1)
            self.assertEqual(server.read_media("g1", "index0.ts"), b"data")
            clock.return_value = 103
            server.store("g1", "index3.ts", b"data")
            self.assertIsNone(server.read_media("g1", "index0.ts"))
            self.assertEqual(server.read_media("g1", "index1.ts"), b"data")
            self.assertEqual(server.playlist_status("g1"), (3, False))

    def test_loopback_upload_publishes_only_complete_segments_to_the_kodi_listener(self):
        from http.client import HTTPConnection
        from urllib.error import HTTPError
        from urllib.parse import urlsplit
        from urllib.request import Request, urlopen
        from media_server import MediaServer

        server = MediaServer("127.0.0.1", "127.0.0.1")
        self.addCleanup(server.close)
        upload = urlsplit(server.start("g1"))
        self.assertEqual(upload.hostname, "127.0.0.1")
        self.assertNotEqual(upload.port, server.server_port)
        connection = HTTPConnection(upload.hostname, upload.port, timeout=2)
        self.addCleanup(connection.close)
        manifest = b"#EXTM3U\n#EXT-X-TARGETDURATION:1\n#EXTINF:1.0,\nindex0.ts\n"

        def put(path, body, chunked=False):
            connection.request("PUT", path, body=body, encode_chunked=chunked)
            with connection.getresponse() as response:
                response.read()
                return response.status

        entry, playlist = server.publish("g1")
        self.assertEqual(put(upload.path, manifest), 409)
        for path in (playlist, server.base + "/g1/index0.ts"):
            with self.assertRaises(HTTPError) as error:
                urlopen(path, timeout=2)
            self.assertEqual(error.exception.code, 404)
            error.exception.close()

        self.assertEqual(put("/g1/index0.ts", iter([b"seg", b"ment"]), chunked=True), 201)
        self.assertEqual(put(upload.path, manifest), 201)
        with urlopen(entry, timeout=2) as reply:
            self.assertIn(playlist.encode(), reply.read())
        with urlopen(playlist, timeout=2) as reply:
            self.assertEqual(reply.read(), manifest)
        with urlopen(server.base + "/g1/index0.ts", timeout=2) as reply:
            self.assertEqual(reply.read(), b"segment")
        with self.assertRaises(HTTPError) as error:
            urlopen(Request(server.base + "/g1/index0.ts", method="PUT", data=b"wrong"), timeout=2)
        self.assertEqual(error.exception.code, 501)
        error.exception.close()

    def test_retired_upload_unblocks_a_producer_waiting_for_kodi(self):
        from concurrent.futures import ThreadPoolExecutor
        from media_server import MediaServer

        server = MediaServer("127.0.0.1", "127.0.0.1", ahead=1)
        self.addCleanup(server.close)
        server.start("g1")
        server.store("g1", "index0.ts", b"first")
        server.store("g1", "index.m3u8", b"#EXTM3U\n#EXT-X-TARGETDURATION:1\n#EXTINF:1,\nindex0.ts\n")
        with ThreadPoolExecutor() as worker:
            upload = worker.submit(server.store, "g1", "index1.ts", b"second")
            try:
                with self.assertRaises(TimeoutError):
                    upload.result(timeout=0.1)
            finally:
                server.finish_uploads("g1")
            with self.assertRaises(InterruptedError):
                upload.result(timeout=2)

    def test_kodi_starts_at_first_segment_before_seeing_the_rest_of_the_playlist(self):
        from urllib.error import HTTPError
        from urllib.request import urlopen
        from media_server import MediaServer

        server = MediaServer("127.0.0.1", "127.0.0.1")
        self.addCleanup(server.close)
        server.start("g1")
        manifest = b"#EXTM3U\n" + b"".join(
            f"#EXTINF:1.001,\nindex{index}.ts\n".encode() for index in range(5)
        )
        for index in range(5):
            server.store("g1", f"index{index}.ts", b"segment")
        server.store("g1", "index.m3u8", manifest)
        _, playlist = server.publish("g1")
        with urlopen(playlist, timeout=2) as reply:
            self.assertNotIn(b"index3.ts", reply.read())
        self.assertFalse(server.has_reader("g1"))
        with urlopen(server.base + "/g1/index0.ts", timeout=2) as reply:
            self.assertEqual(reply.headers.get_content_type(), "video/mp2t")
            self.assertEqual(reply.read(), b"segment")
        with urlopen(playlist, timeout=2) as reply:
            self.assertIn(b"index4.ts", reply.read())
        self.assertTrue(server.has_reader("g1"))
        with self.assertRaises(HTTPError) as error:
            urlopen(server.base + "/startup.json", timeout=2)
        self.assertEqual(error.exception.code, 404)
        error.exception.close()

    def test_opening_manifest_starts_at_first_segment_even_when_encoding_runs_ahead(self):
        from media_server import opening_manifest

        manifest = b"#EXTM3U\n" + b"".join(
            f"#EXTINF:1.0,\nindex{index}.ts\n".encode() for index in range(5)
        ) + b"#EXT-X-ENDLIST\n"
        opening = opening_manifest(manifest)
        self.assertIn(b"index0.ts", opening)
        self.assertIn(b"index2.ts", opening)
        self.assertNotIn(b"index3.ts", opening)
        self.assertNotIn(b"#EXT-X-ENDLIST", opening)

    def test_delivery_rate_expires_when_no_recent_segments_are_sent(self):
        from threading import Lock
        from media_server import MediaServer

        server = MediaServer.__new__(MediaServer)
        server.lock = Lock()
        server.deliveries = {}
        server.generations = {"g1": object()}
        server.record_delivery("g1", 1_000_000, now=10)
        server.record_delivery("g1", 500_000, now=13)
        self.assertAlmostEqual(server.delivery_mbps("g1", now=14), 2.4)
        self.assertAlmostEqual(server.delivery_mbps("g1", now=16), 0.8)
        self.assertIsNone(server.delivery_mbps("g1", now=19))


class StreamResumeTests(unittest.TestCase):
    def test_mpv_records_resume_properties_before_a_short_encode_can_exit(self):
        import os
        import shutil
        from tempfile import TemporaryDirectory
        from stream_process import StreamPipeline, prepare_watch_later, watch_later_arguments, watch_later_file

        executable = shutil.which("mpv") or shutil.which("/opt/homebrew/bin/mpv")
        if executable is None:
            self.skipTest("mpv is unavailable")
        root = Path(__file__).resolve().parents[1]
        with TemporaryDirectory() as folder:
            directory = Path(folder).resolve()
            movie = directory / "clip.y4m"
            frame = b"FRAME\n" + bytes([16]) * 256 + bytes([128]) * 128
            movie.write_bytes(b"YUV4MPEG2 W16 H16 F1:1 Ip A1:1 C420jpeg\n" + frame * 120)
            subtitle = directory / "captions.srt"
            subtitle.write_text("1\n00:01:58,000 --> 00:01:59,999\nTest\n")
            preferences = {"directory": str(directory / "native"), "options": ["start", "aid", "sid"]}
            saved = watch_later_file(preferences, str(movie))
            saved.parent.mkdir()
            saved.write_text("start=118.000000\naid=no\nsid=no\n")
            private = prepare_watch_later(preferences, str(movie), directory / "private")
            argv = [executable, "--no-config", "--no-media-controls", "--no-input-terminal", "--no-keep-open",
                    "--o=" + str(directory / "encoded.mkv"), "--ovc=ffv1", "--reset-on-next-file=aid,sid",
                    "--script=" + str(root / "player/stream_guard.lua"), "--sub-file=" + str(subtitle),
                    *watch_later_arguments(private, None, "auto", "auto"), "--", str(movie)]
            report = directory / "graph-1.json"
            report.write_text('{"target_fps":1}')
            env = dict(os.environ, MPV_HOME=str(directory), XDG_STATE_HOME=str(directory))
            pipeline = StreamPipeline(argv, directory / "p1.sock", env, {"fps": "1"}, report)
            try:
                self.assertEqual(pipeline.source.wait(timeout=10), 0)
                output = StreamOutput(StreamMovie(str(movie)), pipeline, "g1")
                output.confirm()
                self.assertEqual(output.movie.metadata.get("start"), 118)
                self.assertEqual(output.movie.metadata["duration"], 120)
                self.assertEqual([(t["type"], t["selected"]) for t in output.movie.metadata["tracks"]], [("sub", False)])
                self.assertEqual((output.movie.audio, output.movie.subtitle), ("no", "no"))
            finally:
                pipeline.close()

    def test_second_external_subtitle_is_selected_by_path_in_mpv(self):
        import json
        import os
        import shutil
        import subprocess
        from tempfile import TemporaryDirectory
        from stream_process import watch_later_arguments

        executable = shutil.which("mpv") or "/opt/homebrew/bin/mpv"
        guard = Path(__file__).resolve().parents[1] / "player/stream_guard.lua"
        with TemporaryDirectory() as folder:
            root = Path(folder).resolve()
            film = root / "film.y4m"
            pixels = bytes([16]) * 15360 + bytes([128]) * 7680
            film.write_bytes(b"YUV4MPEG2 W160 H96 F1:1 Ip A1:1 C420jpeg\n" + (b"FRAME\n" + pixels) * 2)
            movie = StreamMovie(str(film))
            for name in ("first", "second ü"):
                subtitle = root / (name + ".srt")
                subtitle.write_text("1\n00:00:00,000 --> 00:00:02,000\n" + name + "\n")
                movie = movie.with_track("add-subtitle", str(subtitle))
            movie = movie.with_track("add-subtitle", str(subtitle))
            self.assertEqual(len(movie.external_subtitles), 2)
            report = root / "tracks.json"
            environment = dict(os.environ, MPV_HOME=folder, XDG_STATE_HOME=folder,
                               OPEN_SVPFLOW_STREAM_TRACKS=str(report))
            if movie.requested_subtitle:
                environment["OPEN_SVPFLOW_SUBTITLE"] = movie.requested_subtitle
            args = [executable, "--no-config", "--no-media-controls", "--no-input-terminal", "--load-scripts=no",
                    "--macos-app-activation-policy=prohibited", "--force-window=no", "--script=" + str(guard),
                    "--o=" + str(root / "output.mkv"), "--ovc=ffv1", "--reset-on-next-file=aid,sid",
                    *watch_later_arguments({}, 0, movie.audio, movie.subtitle),
                    *["--sub-file=" + path for path in movie.external_subtitles], "--", str(film)]
            subprocess.run(args, env=environment, capture_output=True, timeout=10, check=True)
            selected = [track["external-filename"] for track in json.loads(report.read_bytes())["track-list"]
                        if track.get("selected")]
            self.assertEqual(selected, [str(subtitle)])
            self.assertIsNone(movie.with_track("subtitle", "no").requested_subtitle)

    def test_only_explicitly_disabled_tracks_override_automatic_selection(self):
        from unittest.mock import Mock

        for value, expected in ((False, "no"), ("no", "no"), ("auto", "auto"), (None, "auto")):
            with self.subTest(value=value):
                client = Mock()
                client.get.side_effect = {"options/aid": value, "options/sid": value}.get
                movie = StreamMovie("/movie.mkv")
                movie.read_tracks(client)
                self.assertEqual((movie.audio, movie.subtitle), (expected, expected))

    def test_stream_save_keeps_other_watch_later_options_and_comments(self):
        from tempfile import TemporaryDirectory
        from stream_process import watch_later_file, write_watch_later

        with TemporaryDirectory() as folder:
            movie = str(Path(folder) / "film.mkv")
            prefs = {"directory": folder, "save": True, "options": ["start", "sid", "volume", "speed"],
                     "write_filename": True}
            path = watch_later_file(prefs, movie)
            header = ("# " + movie + "\n").encode()
            other = b"# keep\r\nvolume=60\r\nspeed=1.5\nsub-font=%7%A=B C D\n"
            path.write_bytes(header + b"start=4\nsid=2\n" + other)
            write_watch_later(prefs, movie, 60, 2, "no")
            write_watch_later(prefs, movie, 70, 2, "no")
            content = path.read_bytes()
            self.assertIn(other, content)
            self.assertEqual(content.count(header), 1)
            self.assertEqual(content.count(b"start="), 1)
            self.assertIn(b"start=70.000000\nsid=no\n", content)
            write_watch_later(prefs, movie, 70, 2, "no", complete=True)
            self.assertFalse(path.exists())

    def test_stream_save_merges_only_watch_later_options_valid_for_this_movie(self):
        import os
        from tempfile import TemporaryDirectory
        from stream_process import watch_later_file, write_watch_later

        with TemporaryDirectory() as folder:
            path = Path(folder).resolve() / "film.mkv"
            path.touch()
            movie_time = 1_700_000_000_900_000_000
            os.utime(path, ns=(movie_time, movie_time))
            for check, seconds, keep in ((True, 1_699_999_999, False), (True, 1_700_000_000, True),
                                         (False, 1_699_999_999, True)):
                with self.subTest(check=check, seconds=seconds):
                    prefs = dict(directory=folder, save=True, check_mtime=check, options=["start", "sid"])
                    marker = watch_later_file(prefs, str(path))
                    marker.write_bytes(b"start=23\nsid=2\nspeed=1.5\nvolume=12\n")
                    os.utime(marker, (seconds, seconds))
                    write_watch_later(prefs, str(path), 7, "auto", "no")
                    extra = b"speed=1.5\nvolume=12\n" if keep else b""
                    self.assertEqual(marker.read_bytes(), b"start=7.000000\nsid=no\n" + extra)
                    if check:
                        self.assertEqual(marker.stat().st_mtime_ns, path.stat().st_mtime_ns)

    def test_watch_later_skips_unverifiable_local_options_but_keeps_url_options(self):
        from tempfile import TemporaryDirectory
        from stream_process import watch_later_file, write_watch_later

        with TemporaryDirectory() as folder:
            prefs = dict(directory=folder, save=True, check_mtime=True, options=["start"])
            missing = str(Path(folder).resolve() / "missing.mkv")
            for movie, extra in ((missing, b""), ("https://example.invalid/clip", b"volume=12\n")):
                with self.subTest(movie=movie):
                    marker = watch_later_file(prefs, movie)
                    marker.write_bytes(b"start=23\nvolume=12\n")
                    write_watch_later(prefs, movie, 7, "auto", "auto")
                    self.assertEqual(marker.read_bytes(), b"start=7.000000\n" + extra)

    def test_streaming_resume_uses_a_private_copy_and_writes_the_kodi_position_in_mpv_format(self):
        import hashlib
        from tempfile import TemporaryDirectory
        from stream_process import prepare_watch_later, write_watch_later

        with TemporaryDirectory() as folder:
            root = Path(folder)
            movie = str(root / "movie.mkv")
            native = root / "native"
            native.mkdir()
            name = hashlib.md5(movie.encode()).hexdigest().upper()
            original = native / name
            original.write_text("start=42.000000\n")
            preferences = {"directory": str(native), "save": True, "resume": True, "options": ["start", "aid"]}
            isolated = prepare_watch_later(preferences, movie, root / "private")
            private = Path(isolated["directory"]) / name
            self.assertEqual(private.read_text(), original.read_text())
            private.unlink()
            self.assertEqual(original.read_text(), "start=42.000000\n")
            write_watch_later(preferences, movie, 60.25, 2, "no")
            self.assertEqual(original.read_text(), "start=60.250000\naid=2\n")

    def test_native_mpv_preferences_are_read_through_included_configs(self):
        import os
        import shutil
        from tempfile import TemporaryDirectory
        from stream_process import watch_later_preferences
        executable = shutil.which('mpv') or shutil.which('/opt/homebrew/bin/mpv')
        if executable is None:
            self.skipTest('mpv is unavailable')
        with TemporaryDirectory() as folder:
            directory = Path(folder)
            config = directory / 'mpv'
            config.mkdir()
            (config / 'mpv.conf').write_text('include=' + str(config / 'resume.conf') + '\n')
            (config / 'resume.conf').write_text('save-position-on-quit=yes\nresume-playback=no\nwatch-later-options=start,aid,sid\n')
            env = dict(os.environ, XDG_CONFIG_HOME=str(directory), XDG_STATE_HOME=str(directory / 'state'))
            root = Path(__file__).resolve().parents[1]
            result = watch_later_preferences(executable, root, env)
            self.assertTrue(result['save'])
            self.assertFalse(result['resume'])
            self.assertEqual(result['options'], ['start', 'aid', 'sid'])

    def test_native_resume_only_applies_when_opening_a_movie(self):
        from unittest.mock import patch
        import policy
        from stream_process import producer_command
        root = Path(__file__).resolve().parents[1]
        document = settings_api.default_document()
        profile = document['stream']
        preferences = {'save': True, 'resume': True, 'directory': '/test/watch_later', 'options': ['start', 'aid', 'sid']}
        with patch.object(policy, 'plugin_paths', return_value=(root / 'lib' / 'libsvpflow1_vs.dylib',)):
            def command(start, audio='auto', subtitle='auto'):
                return producer_command('mpv', root, root / 'lib', document, profile, '/test/ipc', '/test/movie.mkv',
                                        start, audio, subtitle, [], attempt=1, watch_later=preferences,
                                        upload_url="http://127.0.0.1:1234/g1/index.m3u8")
            initial, seek = command(None), command(24.5)
            audio, subtitle = command(None, audio=2), command(None, subtitle='no')
            preferences['resume'] = False
            disabled = command(None)
        self.assertIn('--resume-playback=yes', initial)
        self.assertIn('--watch-later-dir=/test/watch_later', initial)
        self.assertIn('--watch-later-options=start,aid,sid', initial)
        self.assertFalse(any(arg.startswith(('--start=', '--aid=', '--sid=')) for arg in initial))
        self.assertIn('--aid=2', audio)
        self.assertFalse(any(arg.startswith('--sid=') for arg in audio))
        self.assertIn('--sid=no', subtitle)
        self.assertFalse(any(arg.startswith('--aid=') for arg in subtitle))
        self.assertIn('--resume-playback=no', seek)
        self.assertIn('--start=24.5', seek)
        for argv in (seek, disabled):
            self.assertIn('--aid=auto', argv)
            self.assertIn('--sid=auto', argv)
