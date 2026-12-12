from array import array
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from unittest.mock import Mock, patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "player"))
import settings_api
import stream_process
import streaming
from dependencies import plugin_directory
from stream_process import watch_later_file
from stream_source import SharedSource

PLUGINS = Path(os.environ.get("OPEN_SVPFLOW_TEST_PLUGINS", plugin_directory(ROOT)))


def ffmpeg(*args, media=None):
    command = ["ffmpeg", "-v", "error", "-nostdin", *args]
    return subprocess.run(command, input=media, capture_output=True, timeout=15, check=True).stdout


def make_movie(movie):
    video = "color=black:s=320x192:r=24:d=5,drawbox=color=white:t=fill:enable='between(mod(t,2),1,1.2)'"
    tone = "aevalsrc='0.5*sin(2*PI*{}*t)*between(mod(t,2),1,1.2)':s=48000:d=5"
    ffmpeg("-f", "lavfi", "-i", video, "-f", "lavfi", "-i", tone.format(440),
           "-f", "lavfi", "-i", tone.format(880), "-f", "lavfi", "-i", tone.format(660),
           "-map", "0", "-map", "1", "-map", "2", "-map", "3", "-c:v", "libx264", "-g", "48",
           "-c:a:0", "ac3", "-ac:a:0", "6", "-b:a:0", "448k", "-c:a:1", "flac",
           "-c:a:2", "ac3", "-b:a:2", "192k", "-disposition:a:0", "default", str(movie))


@unittest.skipUnless((PLUGINS / "libsvpflow1_vs.dylib").is_file(), "Requires built interpolation plugins")
class StreamAudioTests(unittest.TestCase):
    def setUp(self):
        self.root = Path(self.enterContext(tempfile.TemporaryDirectory(dir="/private/tmp")))
        self.movie = self.root / "two pulses.mkv"
        make_movie(self.movie)
        self.enterContext(patch("streaming.plugin_directory", return_value=PLUGINS))
        self.enterContext(patch.dict(os.environ, HOME=str(self.root), XDG_STATE_HOME=str(self.root),
                                     MPV_HOME=str(self.root), XDG_CONFIG_HOME=str(self.root)))
        self.kodi = self.enterContext(patch("streaming.KodiClient")).return_value
        self.kodi.local_address = self.kodi.host = "127.0.0.1"
        self.kodi.player_for.return_value = 1
        self.kodi.playback.return_value = 0
        self.kodi.response_ms = 1
        self.preferences = {"directory": str(self.root / "saved"), "options": ["start", "aid", "sid"]}
        document = settings_api.default_document()
        document["interpolation"]["backend"] = "cpu"
        (self.root / "settings.json").write_text(json.dumps(document))
        self.startup = {"state": self.root, "resources": ROOT, "files": [str(self.movie)],
                        "runtime": {"mpv": shutil.which("mpv"), "vsscript": None},
                        "profile": dict(document["stream"], width=320, height=192, fps="48",
                                        match_kodi_display=False), "watch_later": self.preferences}

    def expose_redundant_audio(self):
        mux_command = stream_process.mux_command

        def include_any_redundant_audio(*args):
            command = mux_command(*args)
            if "copy_audio" in args[-1]:
                slot = command.index("-map")
                command[slot:slot] = ["-map", "0:a?"]
            return command

        self.enterContext(patch("stream_process.mux_command", side_effect=include_any_redundant_audio))

    def start(self):
        self.session = streaming.StreamSession(self.root, self.startup)
        self.addCleanup(self.session.close)

    def media(self):
        self.session.sleep_assertion = Mock()
        self.session.sleep_assertion.poll.return_value = None
        deadline = time.monotonic() + 15
        while time.monotonic() < deadline:
            self.session.poll()
            self.assertIsNone(self.session.candidate_error)
            output = self.session.current
            server = self.session.server
            if (self.session.candidate is None and self.session.phase.name == "PLAYING"
                    and server.playlist_status(output.generation)[1]):
                segments = server.generations[output.generation].segments
                return b"".join(segments[name] for name in sorted(segments))
            time.sleep(0.03)
        self.fail("Stream did not finish")

    def check_audio(self, track, start, *, codec="ac3"):
        media = self.media()
        self.assertEqual(self.session.current.movie.audio, track)
        self.assertAlmostEqual(self.session.offset, start)
        probe = subprocess.run(["ffprobe", "-v", "error", "-show_streams", "-of", "json", "pipe:0"],
                               input=media, capture_output=True, timeout=10, check=True)
        streams = json.loads(probe.stdout)["streams"]
        self.assertEqual([s["codec_name"] for s in streams if s["codec_type"] == "audio"], [codec])
        tracks = {track["codec_type"]: track for track in streams}
        video, audio = tracks["video"], tracks["audio"]
        self.assertEqual((video["codec_name"], video["r_frame_rate"]), ("h264", "48/1"))
        if codec == "aac":
            self.assertEqual((audio["codec_name"], audio["channels"], audio["sample_rate"]), ("aac", 2, "48000"))
        else:
            self.assertEqual(audio["codec_name"], "ac3")
            original = ffmpeg("-i", str(self.movie), "-map", f"0:a:{track-1}", "-c", "copy", "-f", "ac3", "-")
            copied = ffmpeg("-i", "-", "-map", "0:a", "-c", "copy", "-f", "ac3", "-", media=media)
            self.assertGreater(len(copied), len(original) * (4.8 - start) / 5)
            self.assertTrue(copied in original, "Audio payload differs from the selected AC-3 track")
        pixels = ffmpeg("-i", "-", "-vf", "scale=1:1", "-pix_fmt", "gray", "-f", "rawvideo", "-", media=media)
        samples = array("h", ffmpeg("-i", "-", "-ac", "1", "-f", "s16le", "-", media=media))
        for pulse in (1, 3):
            if pulse < start:
                continue
            begin = max(0, pulse - start - 0.4)
            flash = next(i for i in range(int(begin * 48), len(pixels)) if pixels[i] > 128) / 48
            sound = next(i for i in range(int(begin * 48000), len(samples)) if abs(samples[i]) > 1200) / 48000
            delta = sound + float(audio["start_time"]) - flash - float(video["start_time"])
            self.assertAlmostEqual(flash, pulse - start, delta=0.07)
            self.assertLess(abs(delta), 0.05, (track, start, pulse, delta))
            tone = samples[round((sound + 0.04) * 48000):round((sound + 0.14) * 48000)]
            frequency = 10 * sum(a < 0 <= b for a, b in zip(tone, tone[1:]))
            self.assertAlmostEqual(frequency, {1: 440, 2: 880, 3: 660}[track], delta=15)

    def test_selected_original_and_aac_stay_in_sync_across_controls(self):
        self.expose_redundant_audio()
        self.start()
        self.check_audio(1, 0)
        self.session.request_control({"action": "seek", "value": 2.37})
        self.check_audio(1, 2.37)
        self.session.request_control({"action": "audio", "value": 2})
        self.check_audio(2, 2.37, codec="aac")
        self.session.request_control({"action": "seek", "value": 1.73})
        self.check_audio(2, 1.73, codec="aac")
        self.session.request_control({"action": "pause", "value": True})
        self.session.request_control({"action": "seek", "value": 0.56})
        self.session.request_control({"action": "pause", "value": False})
        self.check_audio(2, 0.56, codec="aac")
        self.session.request_control({"action": "audio", "value": 3})
        self.check_audio(3, 0.56)
        self.kodi.playback.return_value = 0.125
        self.session.request_control({"action": "pause", "value": True})
        self.kodi.playback.return_value = 0
        self.session.request_control({"action": "pause", "value": False})
        self.check_audio(3, 0.685)

    def test_watch_later_track_and_fractional_start(self):
        saved = watch_later_file(self.preferences, str(self.movie))
        saved.parent.mkdir()
        saved.write_text("start=2.375000\naid=3\n")
        self.start()
        self.check_audio(3, 2.375)

    def test_nonzero_transport_timestamps_survive_seek(self):
        transport = self.root / "offset.ts"
        ffmpeg("-i", str(self.movie), "-map", "0:v", "-map", "0:a:0", "-c", "copy",
               "-output_ts_offset", "7.5", str(transport))
        self.movie = transport
        self.startup["files"] = [str(transport)]
        self.start()
        self.check_audio(1, 0)
        self.session.request_control({"action": "seek", "value": 2.37})
        self.check_audio(1, 2.37)

    def test_mp4_aac_keeps_the_original_sampling_rate_and_packets(self):
        movie = self.root / "mono.mp4"
        ffmpeg("-i", str(self.movie), "-map", "0:v", "-map", "0:a:1", "-c:v", "copy",
               "-c:a", "aac", "-ar", "44100", "-ac", "1", str(movie))
        self.startup["files"] = [str(movie)]
        self.start()
        media = self.media()
        source = ffmpeg("-i", str(movie), "-map", "0:a", "-c", "copy", "-f", "adts", "-")
        copied = ffmpeg("-i", "-", "-map", "0:a", "-c", "copy", "-f", "adts", "-", media=media)
        self.assertGreater(len(copied), 0.95 * len(source))
        self.assertTrue(copied in source, "The original AAC packets should be passed through")

    def test_auto_selection_and_copy_continue_past_the_initial_hls_buffer(self):
        movie = self.root / "longer.mkv"
        ffmpeg("-stream_loop", "1", "-i", str(self.movie), "-map", "0", "-c", "copy",
               "-disposition:a:0", "0", "-disposition:a:2", "default", str(movie))
        self.startup["files"] = [str(movie)]
        self.start()
        self.kodi.playback.side_effect = lambda *args, **kwargs: self.session.server.playlist_status("g1")[0] - 2
        media = self.media()
        self.assertEqual(self.session.current.movie.audio, 3)
        original = ffmpeg("-i", str(movie), "-map", "0:a:2", "-c", "copy", "-f", "ac3", "-")
        copied = ffmpeg("-i", "-", "-map", "0:a", "-c", "copy", "-f", "ac3", "-", media=media)
        self.assertTrue(copied == original, "Copy must include the last segment and use the default track")

    def test_muxer_failure_keeps_the_saved_track_and_cached_source(self):
        saved = watch_later_file(self.preferences, str(self.movie))
        saved.parent.mkdir()
        saved.write_text("start=2.375000\naid=3\n")
        with patch.object(stream_process, "mux_command", return_value=["/usr/bin/false"]), \
                patch("stream_source.os.pread", wraps=os.pread) as read:
            self.start()
            self.check_audio(3, 2.375, codec="aac")
            offsets = [call.args[2] for call in read.call_args_list]
            self.assertTrue(offsets)
            self.assertEqual(len(offsets), len(set(offsets)))
            self.assertEqual(self.session.sequence, 2)

    def test_partial_audio_response_switches_to_aac_before_publishing(self):
        read_audio = SharedSource.read_audio
        missed = []

        def partial(source, position):
            if position >= 131072:
                missed.append(position)
                return None
            return read_audio(source, position)

        saved = watch_later_file(self.preferences, str(self.movie))
        saved.parent.mkdir()
        saved.write_text("start=0.56\naid=3\n")
        with patch.object(SharedSource, "read_audio", partial):
            self.start()
            self.check_audio(3, 0.56, codec="aac")
        self.assertTrue(missed)
        self.assertEqual(self.session.sequence, 2)
        self.assertEqual(self.kodi.open.call_count, 1)

    def test_rejected_copy_on_seek_only_retries_the_candidate(self):
        self.start()
        self.check_audio(1, 0)
        self.kodi.open.side_effect = [RuntimeError("Kodi rejected Player.Open"), None]
        self.session.request_control({"action": "seek", "value": 2.37})
        self.check_audio(1, 2.37, codec="aac")
        self.assertEqual(self.session.sequence, 3)
        self.kodi.open.side_effect = None
        self.session.request_control({"action": "audio", "value": 3})
        self.check_audio(3, 2.37)
