import re
import subprocess
import sys
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "player"))
import policy
import settings_api
from stream_process import producer_command


class HLSColorTests(unittest.TestCase):
    def stream_command(self):
        document = settings_api.default_document()
        profile = dict(document["stream"], width=64, height=64, fps="60")
        with patch.object(policy, "plugin_paths", return_value=(ROOT / "lib/plugin",)):
            command = producer_command("mpv", ROOT, ROOT / "lib", document, profile, "socket",
                                       "movie.mkv", None, "auto", "auto", [], attempt=1, upload_url="local")
        return command

    def test_encoder_keeps_the_tonemapped_transfer_and_primaries(self):
        encoder = next(arg for arg in self.stream_command() if arg.startswith("--ovcopts="))
        fields = dict(pair.split("=", 1) for pair in encoder.removeprefix("--ovcopts=").split(","))
        for key in ("colorspace", "color_primaries", "color_trc"):
            self.assertEqual(fields.get(key), "bt709", key)

    def stream_filters(self):
        filters = next(arg for arg in self.stream_command() if arg.startswith("--vf="))
        before, after = re.findall(r"lavfi=\[([^\]]+)\]", filters)
        return before + "," + after

    def convert(self, transfer, primaries, matrix):
        luma = b"".join(v.to_bytes(2, "little") * 1024 for v in (64, 320, 504, 768))
        chroma = (512).to_bytes(2, "little") * 2048
        command = ["ffmpeg", "-nostdin", "-v", "error", "-f", "rawvideo", "-pix_fmt", "yuv420p10le",
                   "-s", "64x64", "-framerate", "60", "-color_range", "tv", "-colorspace", matrix,
                   "-color_primaries", primaries, "-color_trc", transfer, "-i", "pipe:0",
                   "-filter_threads", "1", "-vf", self.stream_filters(), "-frames:v", "1",
                   "-pix_fmt", "yuv420p", "-f", "rawvideo", "pipe:1"]
        result = subprocess.run(command, input=luma + chroma, capture_output=True, timeout=15)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(len(result.stdout), 6144)
        return [result.stdout[i * 1024 + 512] for i in range(4)]

    def test_pq_and_hlg_are_converted_before_sdr_encoding(self):
        pq = self.convert("smpte2084", "bt2020", "bt2020nc")
        hlg = self.convert("arib-std-b67", "bt2020", "bt2020nc")
        self.assertNotEqual(pq, hlg)
        for levels in (pq, hlg):
            self.assertLessEqual(abs(levels[0] - 16), 2)
            self.assertTrue(all(a < b for a, b in zip(levels, levels[1:])), levels)

    def test_bt709_preserves_neutral_luma(self):
        sdr = self.convert("bt709", "bt709", "bt709")
        for value, expected in zip(sdr, (16, 80, 126, 192)):
            self.assertLessEqual(abs(value - expected), 1)
