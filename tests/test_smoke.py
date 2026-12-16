import smoke_mpv
import smoke_plugins
from pathlib import Path
import sys
from typing import override
import unittest


class IntermediateTests(unittest.TestCase):
    @override
    def setUp(self) -> None:
        self.previous = bytes([32] * 4 + [180] * 4 + [32] * 8)
        self.following = bytes([32] * 8 + [180] * 4 + [32] * 4)
        self.intermediate = bytes([32] * 6 + [180] * 4 + [32] * 6)

    def test_translated_intermediate_is_accepted_without_frame_properties(self) -> None:
        metrics = smoke_plugins.check_intermediate(self.previous, self.following, self.intermediate)
        self.assertGreater(metrics['source_delta'], 0.25)
        self.assertGreater(metrics['blend_delta'], 0.25)

    def test_repeated_source_frame_is_rejected(self) -> None:
        module = smoke_plugins
        for repeated in (self.previous, self.following):
            with self.subTest(repeated=repeated), self.assertRaisesRegex(AssertionError, 'source'):
                module.check_intermediate(self.previous, self.following, repeated)

    def test_simple_frame_blend_is_rejected(self) -> None:
        blend = bytes((a + b + 1) // 2 for a, b in zip(self.previous, self.following))
        with self.assertRaisesRegex(AssertionError, 'blend'):
            smoke_plugins.check_intermediate(self.previous, self.following, blend)


class MpvSmokeTests(unittest.TestCase):
    def test_automatic_smoke_uses_simulated_refresh_without_explicit_target(self) -> None:
        module = smoke_mpv
        command = module.build_command(Path('/extracted package'), Path('/temporary motion.y4m'), refresh=240)
        self.assertNotIn('--fps', command)
        self.assertIn('--mpv-option=--vo-null-fps=240', command)
        self.assertIn('--mpv-option=--vo=null', command)
        self.assertIn('--mpv-option=--audio=no', command)

    def test_package_smoke_disables_display_and_audio_and_checks_geometry(self) -> None:
        module = smoke_mpv
        package = Path('/extracted package')
        movie = Path('/temporary motion.y4m')
        command = module.build_command(package, movie)
        launcher = [sys.executable, str(package / "player" / "launch.py")]
        self.assertEqual(command[:2], launcher)
        self.assertIn('--mpv-option=--vo=null', command)
        self.assertIn('--mpv-option=--audio=no', command)
        self.assertIn('--mpv-option=--untimed', command)
        self.assertTrue(any(arg.startswith('--mpv-option=--term-playing-msg=OSVP_SMOKE=') for arg in command))
        media = ['--', str(movie)]
        self.assertEqual(command[-2:], media)


if __name__ == '__main__':
    unittest.main()
