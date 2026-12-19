import base64
import copy
import json
import os
import shutil
from fractions import Fraction
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "player"))
import launch
import policy
from svp_engine import Record, record, refinements, section


def decoded(encoded: str | bytes) -> Record:
    value: object = json.loads(encoded)
    return record(value, "Expected an encoded object")


class RateTests(unittest.TestCase):
    def test_fractional_movie_follows_monitor_instead_of_fivefold_limit(self) -> None:
        self.assertEqual(policy.select_rate(Fraction(24000, 1001), 240), Fraction(240))

    def test_integer_movie_uses_full_monitor_refresh(self) -> None:
        self.assertEqual(policy.select_rate(Fraction(24), 240), Fraction(240))

    def test_automatic_rate_is_not_limited_to_a_fixed_refresh_list(self) -> None:
        for display, expected in ((144, Fraction(144)), (165, Fraction(165)), (240.0024, Fraction(300003, 1250)), (360, Fraction(360))):
            with self.subTest(display=display):
                self.assertEqual(policy.select_rate(Fraction(24), display), expected)

    def test_fractional_monitor_refresh_keeps_a_usable_rational_rate(self) -> None:
        target = policy.select_rate(Fraction(24000, 1001), 239.76023976023976)
        self.assertEqual(target, Fraction(240000, 1001))

    def test_precise_monitor_refresh_keeps_native_phase_denominator_in_range(self) -> None:
        source = Fraction(24000, 1001)
        for display in (239.999994, 144.000001, 59.999999):
            with self.subTest(display=display):
                target = policy.select_rate(source, display)
                self.assertLessEqual(abs(float(target) - display), 0.00001)
                self.assertLessEqual((target / source).denominator, 2147483647)

    def test_automatic_monitor_rate_reaches_native_options(self) -> None:
        target = policy.select_rate(Fraction(24000, 1001), 240.0024)
        smooth = decoded(policy.engine_options(policy.DEFAULT_SETTINGS, Fraction(24000, 1001), target, 10)["smooth"])
        expected_rate = {"num": 300003, "den": 1250, "abs": True}
        self.assertEqual(smooth["rate"], expected_rate)

    def test_monitor_above_source_accepts_less_than_double_rate(self) -> None:
        self.assertEqual(policy.select_rate(Fraction(60), 100), Fraction(100))

    def test_monitor_at_or_below_source_prevents_interpolation(self) -> None:
        for display in (60, 59.94):
            with self.subTest(display=display):
                with self.assertRaisesRegex(ValueError, "higher"):
                    policy.select_rate(Fraction(60), display)

    def test_invalid_or_unrepresentable_monitor_rate_prevents_interpolation(self) -> None:
        for display in (None, "unknown", 0, -1, float("nan"), float("inf"), 2147483648):
            with self.subTest(display=display):
                with self.assertRaises(ValueError):
                    policy.select_rate(Fraction(24), display)

    def test_explicit_rate_supports_bbb_30_to_60_without_display(self) -> None:
        self.assertEqual(policy.select_rate(Fraction(30), 0, "60"), Fraction(60))

    def test_high_source_and_explicit_target_rates_have_no_test_ceiling(self) -> None:
        self.assertEqual(policy.source_rate(120), Fraction(120))
        self.assertEqual(policy.select_rate(Fraction(120), 0, "360"), Fraction(360))
        self.assertEqual(policy.select_rate(Fraction(120), 0, "144"), Fraction(144))

    def test_precise_automatic_refresh_is_native_safe_for_high_source_rates(self) -> None:
        source = Fraction(120000, 1001)
        target = policy.select_rate(source, 240.000001)
        self.assertLessEqual(abs(float(target) - 240.000001), 0.00001)
        self.assertLessEqual((target / source).denominator, 2147483647)
        self.assertIsInstance(policy.engine_options(policy.DEFAULT_SETTINGS, source, target, 16), dict)

    def test_explicit_rate_rejects_native_phase_denominator_overflow(self) -> None:
        with self.assertRaisesRegex(ValueError, "native"):
            policy.select_rate(Fraction(24000, 1001), 0, "239000001/1000000")

    def test_native_phase_shift_overflow_is_rejected(self) -> None:
        with self.assertRaisesRegex(ValueError, "native"):
            policy.select_rate(Fraction(1), 0, "8388608")

    def test_unknown_display_has_an_actionable_error(self) -> None:
        with self.assertRaisesRegex(ValueError, "Display refresh rate is unavailable"):
            policy.select_rate(Fraction(24), 0)

    def test_exact_119_display_is_not_promoted_to_120(self) -> None:
        self.assertEqual(policy.select_rate(Fraction(24), 119), Fraction(119))

    def test_source_fps_normalizes_decimal_ntsc_metadata(self) -> None:
        self.assertEqual(policy.source_rate(23.976), Fraction(24000, 1001))
        self.assertEqual(policy.source_rate(29.97), Fraction(30000, 1001))

    def test_invalid_rates_are_rejected(self) -> None:
        for value in (0, -1, float("nan"), float("inf"), True, 2147483648):
            with self.subTest(value=value), self.assertRaises(ValueError):
                policy.source_rate(value)
        for target in ("0", "-60", "1/0", "nan", "24", "2147483648"):
            with self.subTest(value=target), self.assertRaises(ValueError):
                policy.select_rate(Fraction(24), 240, target)

    def test_unrepresentable_source_rate_is_not_rounded_to_zero(self) -> None:
        with self.assertRaises(ValueError):
            policy.source_rate(0.000000001)


class SettingsTests(unittest.TestCase):
    def test_example_settings_match_the_launcher_defaults(self) -> None:
        self.assertEqual(policy.read_settings(ROOT / "player" / "settings.json"), policy.DEFAULT_SETTINGS)

    def test_all_eleven_settings_reach_the_native_options(self) -> None:
        cases = (
            ("interpolation_mode", 1, "smooth", ("scene", "mode"), 1),
            ("shader", 22, "smooth", ("algo",), 22),
            ("artifacts_masking", {"cover": 65, "area": 10}, "smooth", ("mask",), {"cover": 65, "area": 10, "still": False, "peel": False}),
            ("motion_precision", 1, "super", ("pel",), 1),
            ("motion_grid", {"block": 8, "overlap": 1}, "analyse", ("block",), {"w": 8, "h": 8, "overlap": 1}),
            ("decrease_grid_step", 1, "analyse", ("refine",), [{"thsad": 200}]),
            ("search_radius", {"fine": 0, "coarse": -6}, "analyse", ("main", "search", "coarse", "distance"), -6),
            ("wide_search", False, "analyse", ("main", "search", "coarse", "bad", "range"), 0),
            ("coarse_width", 1024, "analyse", ("main", "search", "coarse", "width"), 1024),
            ("scene_changes", "blend", "smooth", ("scene", "blend"), True),
            ("duplicate_frames_removal", True, "smooth", ("dedup",), 1),
        )
        controls = {case[0] for case in cases}
        metadata = {"schema", "rate_mode", "output_bits", "backend", "gpu_device", "buffered_frames", "concurrent_frames", "native", "dither"}
        self.assertEqual(controls, set(policy.DEFAULT_SETTINGS) - metadata)
        for key, value, stage, path, expected in cases:
            with self.subTest(setting=key):
                changed: Record = dict(copy.deepcopy(policy.DEFAULT_SETTINGS))
                changed[key] = value
                actual: object = decoded(policy.engine_options(changed, Fraction(24), Fraction(48), 8)[stage])
                for part in path:
                    actual = record(actual, "Missing " + part)[part]
                self.assertEqual(actual, expected)

    def test_nonregular_settings_file_is_rejected_without_waiting_for_a_writer(self) -> None:
        if not hasattr(os, "mkfifo"):
            self.skipTest("Requires a POSIX named pipe")
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "settings.json"
            os.mkfifo(path)
            try:
                completed = subprocess.run([sys.executable, "-B", str(ROOT / "player" / "launch.py"), "--settings", str(path), "--", str(path)], capture_output=True, text=True, timeout=2)
            except subprocess.TimeoutExpired:
                self.fail("Settings input blocked waiting for a named-pipe writer")
            self.assertEqual(completed.returncode, 2)
            self.assertIn("regular", completed.stderr.lower())

    def test_default_options_keep_analysis_and_protection_settings(self) -> None:
        options = policy.engine_options(policy.DEFAULT_SETTINGS, Fraction(24), Fraction(120), 10)
        sup, analyse, smooth = (decoded(options[key]) for key in ("super", "analyse", "smooth"))
        self.assertEqual(sup["pel"], 2)
        expected_block = {"w": 16, "h": 16, "overlap": 2}
        self.assertEqual(analyse["block"], expected_block)
        expected_rate = {"num": 5, "den": 1, "abs": False}
        self.assertEqual(smooth["rate"], expected_rate)
        self.assertEqual(smooth["algo"], 23)
        self.assertEqual(section(smooth, "mask")["cover"], 80)
        self.assertTrue(section(smooth, "scene")["force13"])
        self.assertFalse(section(smooth, "scene")["blend"])

    def test_settings_reject_unknown_keys_and_non_boolean_values(self) -> None:
        for change in ({"unexpected": 1}, {"wide_search": "false"}, {"shader": 12}):
            value: Record = dict(copy.deepcopy(policy.DEFAULT_SETTINGS))
            value.update(change)
            with self.subTest(change=change), self.assertRaises(ValueError):
                policy.validate_settings(value)

    def test_high_depth_dedup_is_rejected(self) -> None:
        settings = copy.deepcopy(policy.DEFAULT_SETTINGS)
        settings["duplicate_frames_removal"] = True
        for bits in (10, 16):
            with self.subTest(bits=bits), self.assertRaisesRegex(ValueError, "8-bit"):
                policy.engine_options(settings, Fraction(24), Fraction(120), bits)

    def test_native_supported_coarse_widths_are_forwarded(self) -> None:
        for width in (0, 64, 3840, 2147483647):
            with self.subTest(width=width):
                settings = copy.deepcopy(policy.DEFAULT_SETTINGS)
                settings["coarse_width"] = width
                options = policy.engine_options(settings, Fraction(24), Fraction(120), 8)
                self.assertEqual(section(decoded(options["analyse"]), "main", "search", "coarse")["width"], width)
        for width in (-1, 2147483648, True):
            settings = copy.deepcopy(policy.DEFAULT_SETTINGS)
            settings["coarse_width"] = width
            with self.subTest(width=width), self.assertRaises(ValueError):
                policy.validate_settings(settings)

    def test_half_pixel_precision_supports_nonzero_fine_search(self) -> None:
        settings = copy.deepcopy(policy.DEFAULT_SETTINGS)
        settings["search_radius"]["fine"] = -4
        options = policy.engine_options(settings, Fraction(24), Fraction(120), 8)
        self.assertEqual(decoded(options["super"])["pel"], 2)
        self.assertEqual(section(decoded(options["analyse"]), "main", "search")["distance"], -4)

    def test_refinement_accepts_native_supported_grids_and_fine_search(self) -> None:
        for block, overlap in ((8, 0), (8, 2), (16, 1), (32, 3)):
            with self.subTest(block=block, overlap=overlap):
                settings = copy.deepcopy(policy.DEFAULT_SETTINGS)
                settings["decrease_grid_step"] = 1
                settings["motion_grid"] = {"block": block, "overlap": overlap}
                settings["search_radius"]["fine"] = -2
                options = policy.engine_options(settings, Fraction(24), Fraction(120), 8)
                expected_refine = [{"thsad": 200}]
                self.assertEqual(decoded(options["analyse"])["refine"], expected_refine)

    def test_refinement_rejects_native_one_pixel_overlap(self) -> None:
        settings = copy.deepcopy(policy.DEFAULT_SETTINGS)
        settings["decrease_grid_step"] = 1
        settings["motion_grid"] = {"block": 8, "overlap": 1}
        with self.assertRaisesRegex(ValueError, "overlap"):
            policy.engine_options(settings, Fraction(24), Fraction(120), 8)

    def test_cpu_synthesis_accepts_native_high_depth_reference_rendering(self) -> None:
        for bits in (10, 16):
            with self.subTest(bits=bits):
                options = policy.engine_options(policy.DEFAULT_SETTINGS, Fraction(24), Fraction(120), bits, gpu=False)
                self.assertEqual(decoded(options["super"])["gpu"], 0)
                self.assertTrue(decoded(options["analyse"])["exact"])
                self.assertEqual(decoded(options["smooth"])["gpuid"], -1)

    def test_cpu_synthesis_rejects_native_odd_overlap(self) -> None:
        for block, overlap, refinement in ((8, 1, 0), (16, 1, 1)):
            settings = copy.deepcopy(policy.DEFAULT_SETTINGS)
            settings["motion_grid"] = {"block": block, "overlap": overlap}
            settings["decrease_grid_step"] = refinement
            with self.subTest(block=block, refinement=refinement), self.assertRaisesRegex(ValueError, "overlap"):
                policy.engine_options(settings, Fraction(24), Fraction(120), 8, gpu=False)

    def test_gpu_synthesis_accepts_native_16_bit_depth(self) -> None:
        options = policy.engine_options(policy.DEFAULT_SETTINGS, Fraction(120), Fraction(144), 16)
        expected_rate = {"num": 144, "den": 1, "abs": True}
        self.assertEqual(decoded(options["smooth"])["rate"], expected_rate)

    def test_double_rate_is_required_only_for_native_scene_mode_two(self) -> None:
        for mode in (0, 1, 3):
            settings = copy.deepcopy(policy.DEFAULT_SETTINGS)
            settings["interpolation_mode"] = mode
            options = policy.engine_options(settings, Fraction(60), Fraction(100), 8)
            expected_rate = {"num": 100, "den": 1, "abs": True}
            self.assertEqual(decoded(options["smooth"])["rate"], expected_rate)
        settings = copy.deepcopy(policy.DEFAULT_SETTINGS)
        settings["interpolation_mode"] = 2
        with self.assertRaisesRegex(ValueError, "mode 2"):
            policy.engine_options(settings, Fraction(60), Fraction(100), 8)

    def test_unsafe_relative_rate_products_use_native_absolute_options(self) -> None:
        source = Fraction(2147483647, 1000000)
        target = policy.select_rate(source, 0, "2147483647")
        options = policy.engine_options(policy.DEFAULT_SETTINGS, source, target, 8)
        expected_rate = {"num": 2147483647, "den": 1, "abs": True}
        self.assertEqual(decoded(options["smooth"])["rate"], expected_rate)

    def test_direct_engine_options_reject_native_unsafe_rates(self) -> None:
        for source, target in ((Fraction(24000, 1001), Fraction(239000001, 1000000)), (Fraction(1), Fraction(8388608)), (Fraction(24), Fraction(2147483648))):
            with self.subTest(source=source, target=target), self.assertRaisesRegex(ValueError, "native"):
                policy.engine_options(policy.DEFAULT_SETTINGS, source, target, 8)

    def test_noninteger_output_ratio_uses_absolute_rate(self) -> None:
        options = policy.engine_options(policy.DEFAULT_SETTINGS, Fraction(25), Fraction(120), 8)
        expected_rate = {"num": 120, "den": 1, "abs": True}
        self.assertEqual(decoded(options["smooth"])["rate"], expected_rate)

    def test_cpu_smoke_options_do_not_initialize_opencl(self) -> None:
        options = policy.engine_options(policy.DEFAULT_SETTINGS, Fraction(24), Fraction(48), 8, gpu=False)
        self.assertEqual(decoded(options["super"])["gpu"], 0)
        self.assertTrue(decoded(options["analyse"])["exact"])
        self.assertEqual(decoded(options["smooth"])["gpuid"], -1)

    def test_partial_settings_fill_defaults_without_mutating_the_input(self) -> None:
        original = {"adaptive": 123}
        value = {"search_radius": {"fine": -12}, "native": {"smooth": {"scene": original}}}
        settings = policy.validate_settings(value)
        if settings["schema"] != 1:
            self.fail("Legacy settings expected")
        expected_search_radius = {"fine": -12, "coarse": -8}
        self.assertEqual(settings["search_radius"], expected_search_radius)
        self.assertEqual(settings["output_bits"], 8)
        self.assertEqual(settings["backend"], "gpu")
        self.assertEqual(settings["gpu_device"], 0)
        self.assertEqual(settings["buffered_frames"], "auto")
        self.assertEqual(settings["concurrent_frames"], "auto")
        self.assertEqual(settings["native"]["super"], dict[str, object]())
        section(settings["native"]["smooth"], "scene")["adaptive"] = 0
        self.assertEqual(original["adaptive"], 123)

    def test_output_depth_and_backend_controls_reject_invalid_choices(self) -> None:
        for bits in (8, 10, 16, "source"):
            with self.subTest(bits=bits):
                self.assertEqual(policy.validate_settings({"output_bits": bits})["output_bits"], bits)
        for change in ({"output_bits": 12}, {"output_bits": True}, {"backend": "auto"}, {"gpu_device": -1}, {"gpu_device": True}, {"buffered_frames": 0}, {"concurrent_frames": -1}):
            with self.subTest(change=change), self.assertRaises(ValueError):
                policy.validate_settings(change)

    def test_configured_backend_and_gpu_device_reach_native_options(self) -> None:
        gpu = policy.engine_options({"gpu_device": 12}, Fraction(24), Fraction(120), 8)
        self.assertEqual(decoded(gpu["super"])["gpu"], 1)
        self.assertEqual(decoded(gpu["analyse"])["gpuid"], 12)
        self.assertEqual(decoded(gpu["smooth"])["gpuid"], 12)
        cpu = policy.engine_options({"backend": "cpu"}, Fraction(24), Fraction(120), 8)
        self.assertEqual(decoded(cpu["super"])["gpu"], 0)
        self.assertTrue(decoded(cpu["analyse"])["exact"])
        self.assertEqual(decoded(cpu["smooth"])["gpuid"], -1)
        forced = policy.engine_options({"backend": "cpu"}, Fraction(24), Fraction(120), 8, gpu=True)
        self.assertEqual(decoded(forced["super"])["gpu"], 1)

    def test_unimplemented_shaders_are_rejected_even_in_native_overrides(self) -> None:
        for shader in range(90, 101):
            for settings in ({"shader": shader}, {"native": {"smooth": {"algo": shader}}}):
                with self.subTest(settings=settings), self.assertRaises(ValueError):
                    policy.engine_options(settings, Fraction(24), Fraction(48), 8)

    def test_all_native_algorithms_and_quarter_pixel_precision_are_available(self) -> None:
        for shader in (1, 2, 11, 13, 21, 22, 23):
            with self.subTest(shader=shader):
                options = policy.engine_options({"shader": shader, "motion_precision": 4}, Fraction(24), Fraction(120), 8)
                self.assertEqual(decoded(options["smooth"])["algo"], shader)
                self.assertEqual(decoded(options["super"])["pel"], 4)

    def test_native_overrides_merge_last_and_keep_other_default_options(self) -> None:
        settings = {"native": {
            "super": {"scale": {"down": 2}},
            "analyse": {"block": {"w": 16, "h": 8}, "main": {"search": {"type": 2, "distance": -16, "coarse": {"trymany": True}}, "penalty": {"lambda": 2.5, "plevel": 1.0}}, "refine": [{"thsad": 100, "search": {"type": 3, "distance": 4}}]},
            "smooth": {"algo": 2, "scene": {"adaptive": 123, "luma": 2.0, "limits": {"m1": 1200}}, "mask": {"cover": 0, "area": 200, "area_sharp": 0.8}, "debug": {"vectors": True, "qmap": True, "tt": True}, "gpu_qn": 4, "linear": False, "dither": True},
        }}
        options = {key: decoded(value) for key, value in policy.engine_options(settings, Fraction(24), Fraction(120), 8).items()}
        expected_scale = {"up": 0, "down": 2}
        self.assertEqual(options["super"]["scale"], expected_scale)
        expected_block = {"w": 16, "h": 8, "overlap": 2}
        self.assertEqual(options["analyse"]["block"], expected_block)
        self.assertEqual(section(options["analyse"], "main", "search")["type"], 2)
        self.assertEqual(section(options["analyse"], "main", "search", "coarse")["distance"], -8)
        self.assertTrue(section(options["analyse"], "main", "search", "coarse")["trymany"])
        expected_penalty = {"lambda": 2.5, "plevel": 1.0}
        self.assertEqual(section(options["analyse"], "main")["penalty"], expected_penalty)
        expected_refine = [{"thsad": 100, "search": {"type": 3, "distance": 4}}]
        self.assertEqual(options["analyse"]["refine"], expected_refine)
        self.assertEqual(section(options["smooth"], "scene", "limits")["m1"], 1200)
        self.assertEqual(section(options["smooth"], "scene", "limits")["m2"], 2800)
        self.assertEqual(section(options["smooth"], "mask")["cover"], 0)
        self.assertEqual(section(options["smooth"], "mask")["area"], 200)
        self.assertTrue(section(options["smooth"], "debug")["vectors"])
        self.assertTrue(section(options["smooth"], "debug")["tt"])
        self.assertEqual(options["smooth"]["gpu_qn"], 4)
        self.assertFalse(options["smooth"]["linear"])
        self.assertTrue(options["smooth"]["dither"])

    def test_flat_controls_allow_native_masks_search_ranges_and_refinement_counts(self) -> None:
        settings = {"artifacts_masking": {"cover": 0, "area": 200}, "search_radius": {"fine": -16, "coarse": 32}, "motion_grid": {"block": 32, "overlap": 0}, "decrease_grid_step": 3}
        options = {key: decoded(value) for key, value in policy.engine_options(settings, Fraction(24), Fraction(120), 8).items()}
        self.assertEqual(section(options["smooth"], "mask")["cover"], 0)
        self.assertEqual(section(options["smooth"], "mask")["area"], 200)
        self.assertEqual(section(options["analyse"], "main", "search")["distance"], -16)
        self.assertEqual(len(refinements(options["analyse"]["refine"])), 3)

    def test_native_structural_timing_and_backend_keys_are_reserved(self) -> None:
        for section, key, value in (("super", "gpu", 0), ("analyse", "gpu", 0), ("analyse", "gpuid", 1), ("smooth", "rate", {"num": 100000000000}), ("smooth", "api", 2), ("smooth", "gpuid", -1), ("smooth", "render", "null")):
            with self.subTest(section=section, key=key), self.assertRaisesRegex(ValueError, "reserved"):
                policy.validate_settings({"native": {section: {key: value}}})

    def test_native_overrides_cannot_bypass_scene_depth_and_overlap_guards(self) -> None:
        cases: tuple[tuple[Record, int, str, str], ...] = (
            ({"native": {"smooth": {"scene": {"mode": 2}}}}, 8, "gpu", "mode 2"),
            ({"native": {"smooth": {"dedup": 0.25}}}, 16, "gpu", "8-bit"),
            ({"native": {"analyse": {"block": {"w": 8, "h": 8, "overlap": 1}}}}, 8, "cpu", "overlap"),
            ({"native": {"analyse": {"refine": [{}, {}, {}]}}}, 8, "gpu", "refinement"),
            ({"native": {"super": {"pel": 4}}}, 16, "cpu", "precision"),
            ({"native": {"smooth": {"cubic": 1}}}, 8, "cpu", "cubic"),
            ({"native": {"smooth": {"block": True}}}, 8, "gpu", "block"),
        )
        for settings, bits, backend, message in cases:
            settings["backend"] = backend
            with self.subTest(settings=settings), self.assertRaisesRegex(ValueError, message):
                policy.engine_options(settings, Fraction(60), Fraction(100), bits)

    def test_native_overrides_are_validated_after_replacing_flat_controls(self) -> None:
        options = policy.engine_options({"interpolation_mode": 2, "duplicate_frames_removal": True, "native": {"smooth": {"scene": {"mode": 0}, "dedup": 0}}}, Fraction(60), Fraction(100), 16)
        self.assertEqual(section(decoded(options["smooth"]), "scene")["mode"], 0)
        self.assertEqual(decoded(options["smooth"])["dedup"], 0)

    def test_native_search_overrides_cannot_bypass_integer_arithmetic_guards(self) -> None:
        for analyse in ({"main": {"search": {"distance": -2147483647}}}, {"main": {"search": {"coarse": {"distance": 2147483648}}}}, {"refine": [{"search": {"distance": -2147483648}}]}):
            with self.subTest(analyse=analyse), self.assertRaisesRegex(ValueError, "search"):
                policy.engine_options({"native": {"analyse": analyse}}, Fraction(24), Fraction(120), 8)

    def test_native_metric_scaling_rejects_overflow_after_overrides(self) -> None:
        cases = (
            {"main": {"penalty": {"lsad": 4194304}}},
            {"main": {"penalty": {"lsad": -4194305}}},
            {"main": {"search": {"coarse": {"bad": {"sad": 4194304}}}}},
            {"main": {"search": {"coarse": {"bad": {"sad": -4194305}}}}},
            {"refine": [{"thsad": 16777216}]},
            {"refine": [{"thsad": -16777217}]},
        )
        for analyse in cases:
            with self.subTest(analyse=analyse), self.assertRaisesRegex(ValueError, "scaled"):
                policy.engine_options({"native": {"analyse": analyse}}, Fraction(24), Fraction(120), 8)

    def test_native_metric_bounds_follow_rectangular_blocks_and_refinement_stage(self) -> None:
        for width, height, low, high in ((16, 16, -4194304, 4194303), (8, 4, -33554432, 33554431), (32, 32, -1048576, 1048575)):
            for metric in (low, high):
                with self.subTest(width=width, height=height, metric=metric):
                    settings = {"native": {"analyse": {"block": {"w": width, "h": height, "overlap": 0}, "main": {"penalty": {"lsad": metric}, "search": {"coarse": {"bad": {"sad": metric}}}}}}}
                    analyse = decoded(policy.engine_options(settings, Fraction(24), Fraction(120), 8)["analyse"])
                    self.assertEqual(section(analyse, "main", "penalty")["lsad"], metric)
                    self.assertEqual(section(analyse, "main", "search", "coarse", "bad")["sad"], metric)
        stages = [{"thsad": 4194303}, {"thsad": 16777215}, {"thsad": 67108863}]
        grid = {"block": 32, "overlap": 0}
        refined = {"motion_grid": grid, "native": {"analyse": {"refine": stages}}}
        analyse = decoded(policy.engine_options(refined, Fraction(24), Fraction(120), 8)["analyse"])
        expected_refine = [{"thsad": 4194303}, {"thsad": 16777215}, {"thsad": 67108863}]
        self.assertEqual(analyse["refine"], expected_refine)
        for index, value in ((0, 4194304), (1, 16777216), (2, 67108864)):
            changed = copy.deepcopy(stages)
            changed[index]["thsad"] = value
            invalid = {"motion_grid": grid, "native": {"analyse": {"refine": changed}}}
            with self.subTest(stage=index), self.assertRaisesRegex(ValueError, "scaled"):
                policy.engine_options(invalid, Fraction(24), Fraction(120), 8)

    def test_larger_native_settings_and_graph_payload_round_trip(self) -> None:
        settings = {"native": {"smooth": {"debug": {"label": "x" * 20000}}}}
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "settings.json"
            path.write_text(json.dumps(settings))
            loaded = policy.read_settings(path)
        token = policy.encode_payload({"schema": 1, "plugins": "/plugins", "settings": loaded, "profile": "smooth", "fps": "120"})
        loaded_payload = policy.decode_payload(token)
        self.assertNotIn("profile", loaded_payload)
        self.assertEqual(section(loaded_payload["settings"]["native"]["smooth"], "debug")["label"], "x" * 20000)
        with self.assertRaises(ValueError):
            policy.validate_settings({"native": {"smooth": {"linear": float("nan")}}})

    def test_dither_defaults_fast_and_preserves_explicit_quality_choice(self) -> None:
        self.assertEqual(policy.validate_settings({})["dither"], "ordered")
        for name in ("none", "ordered", "random", "error_diffusion"):
            self.assertEqual(policy.validate_settings({"dither": name})["dither"], name)
        invalid_values: tuple[object, ...] = ("invalid", None, 1, list[object](), dict[str, object]())
        for invalid in invalid_values:
            with self.subTest(value=invalid), self.assertRaises(ValueError):
                policy.validate_settings({"dither": invalid})


class LauncherTests(unittest.TestCase):
    def test_explicit_external_vsscript_is_set_only_in_child_environment(self) -> None:
        original = {"PATH": "/usr/bin", "KEEP": "value"}
        with tempfile.TemporaryDirectory(prefix="external VS ") as temp:
            library = Path(temp) / "libvsscript.dylib"
            library.write_bytes(b"library")
            result = launch.runtime_environment(library, original)
            self.assertEqual(result["VSSCRIPT_PATH"], str(library.resolve()))
            self.assertEqual(result["KEEP"], "value")
            self.assertNotIn("VSSCRIPT_PATH", original)
            self.assertNotIn("PYTHONHOME", result)

    def test_existing_external_vsscript_override_is_preserved(self) -> None:
        result = launch.runtime_environment(None, {"VSSCRIPT_PATH": "/custom/libvsscript.dylib"})
        self.assertEqual(result["VSSCRIPT_PATH"], "/custom/libvsscript.dylib")

    def test_temporary_runtime_keeps_existing_xdg_mpv_config_and_scripts_visible(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            config = root / "user-config" / "mpv"
            scripts = config / "scripts"
            scripts.mkdir(parents=True)
            (config / "mpv.conf").write_text("volume=40\n")
            (scripts / "example.lua").write_text("return true\n")
            environment = {"HOME": str(root / "home"), "XDG_CONFIG_HOME": str(config.parent), "PATH": "/usr/bin"}
            child_root = root / "child-config"
            result = launch.runtime_environment(None, environment, child_root)
            child_mpv = Path(result["XDG_CONFIG_HOME"]) / "mpv"
            self.assertTrue(child_mpv.is_symlink())
            self.assertEqual((child_mpv / "mpv.conf").read_text(), "volume=40\n")
            self.assertEqual((child_mpv / "scripts" / "example.lua").read_text(), "return true\n")
            self.assertEqual((config / "mpv.conf").read_text(), "volume=40\n")
            self.assertEqual(environment["XDG_CONFIG_HOME"], str(config.parent))

    def test_temporary_runtime_uses_home_config_when_xdg_is_unset(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            home = root / "home"
            config = home / ".config" / "mpv"
            config.mkdir(parents=True)
            (config / "mpv.conf").write_text("keep-open=yes\n")
            child_root = root / "child-config"
            child_root.mkdir()
            result = launch.runtime_environment(None, {"HOME": str(home), "PATH": "/usr/bin"}, child_root)
            self.assertEqual((Path(result["XDG_CONFIG_HOME"]) / "mpv" / "mpv.conf").read_text(), "keep-open=yes\n")

    def test_temporary_runtime_does_not_create_missing_user_mpv_configuration(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            original = root / "absent-user-config"
            child_root = root / "child-config"
            child_root.mkdir()
            result = launch.runtime_environment(None, {"HOME": str(root / "home"), "XDG_CONFIG_HOME": str(original), "PATH": "/usr/bin"}, child_root)
            self.assertFalse(original.exists())
            self.assertFalse((Path(result["XDG_CONFIG_HOME"]) / "mpv").exists())

    def test_temporary_runtime_preserves_explicit_mpv_home(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            child_root = root / "child-config"
            child_root.mkdir()
            environment = {"HOME": str(root / "home"), "MPV_HOME": str(root / "legacy-mpv"), "PATH": "/usr/bin"}
            result = launch.runtime_environment(None, environment, child_root)
            self.assertEqual(result["MPV_HOME"], str(root / "legacy-mpv"))
            self.assertEqual(environment["MPV_HOME"], str(root / "legacy-mpv"))

    def test_runtime_discovery_does_not_execute_a_local_shadow_module(self) -> None:
        environment = dict(os.environ)
        environment.pop("VSSCRIPT_PATH", None)
        with tempfile.TemporaryDirectory(prefix="VS discovery ") as temp:
            root = Path(temp)
            marker = root / "shadow-executed"
            (root / "vapoursynth.py").write_text("from pathlib import Path\nPath(" + repr(str(marker)) + ").write_text('unexpected import')\nraise ImportError('local shadow')\n")
            previous = Path.cwd()
            try:
                os.chdir(root)
                launch.runtime_environment(None, environment, root / "config")
            finally:
                os.chdir(previous)
            self.assertFalse(marker.exists(), "Installed-runtime discovery imported the working directory")

    def test_installed_vapoursynth_configuration_uses_owned_temporary_directory(self) -> None:
        if not shutil.which("vspipe"):
            self.skipTest("External VapourSynth is not installed")
        with tempfile.TemporaryDirectory(prefix="VS child config ") as temp:
            try:
                result = launch.runtime_environment(None, os.environ, temp)
            except TypeError:
                self.fail("Temporary VapourSynth runtime configuration is not implemented")
            library = result.get("VSSCRIPT_PATH")
            if not library or not (Path(library).parent / "__main__.py").is_file():
                self.skipTest("Installed VapourSynth does not use the Python-package configuration")
            self.assertEqual(result["XDG_CONFIG_HOME"], temp)
            config = Path(temp) / "vapoursynth" / "vapoursynth.toml"
            self.assertTrue(config.is_file())
            self.assertIn(library, config.read_text())

    def test_real_mpv_parser_accepts_padded_graph_payload_and_special_paths(self) -> None:
        if not shutil.which("mpv"):
            self.skipTest("External mpv is not installed")
        with tempfile.TemporaryDirectory(prefix="mpv parser ") as temp:
            root = Path(temp)
            movie = root / "movie.mkv"
            movie.write_bytes(b"movie")
            graph = root / "graph, with space.vpy"
            graph.write_text("video_in.set_output()\n")
            for suffix in ("lib", "libs", "libss"):
                plugins = root / suffix
                plugins.mkdir()
                for name in ("libsvpflow1_vs.dylib", "libsvpflow2_vs.dylib"):
                    (plugins / name).write_bytes(b"plugin")
                payload = policy.encode_payload({"schema": 1, "plugins": str(plugins.resolve()), "settings": policy.DEFAULT_SETTINGS, "fps": "48"})
                if payload.endswith("="):
                    argv = policy.build_command(shutil.which("mpv"), movie, graph, plugins, policy.DEFAULT_SETTINGS, fps="48")
                    result = subprocess.run(argv[:-2] + ["--no-config", "--load-scripts=no", "--vo=null", "--audio=no", "--idle=no"], capture_output=True, text=True, timeout=10)
                    self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                    break
            else:
                self.fail("No padded transport fixture was constructed")

    def test_launch_command_preserves_spaces_and_passes_graph_data_without_shell(self) -> None:
        with tempfile.TemporaryDirectory(prefix="player space ") as temp:
            root = Path(temp)
            movie = root / "local movie.mkv"
            movie.write_bytes(b"movie")
            plugins = root / "lib"
            plugins.mkdir()
            for name in ("libsvpflow1_vs.dylib", "libsvpflow2_vs.dylib"):
                (plugins / name).write_bytes(b"plugin")
            argv = policy.build_command("mpv", movie, ROOT / "player" / "graph.vpy", plugins, policy.DEFAULT_SETTINGS, fps="360")
            self.assertEqual(argv[0], "mpv")
            expected_tail = ["--", str(movie.resolve())]
            self.assertEqual(argv[-2:], expected_tail)
            self.assertIn("--hr-seek-framedrop=no", argv)
            self.assertFalse(any(arg.startswith("--framedrop=") for arg in argv))
            self.assertNotIn("--no-config", argv)
            self.assertNotIn("--load-scripts=no", argv)
            vf = next(arg for arg in argv if arg.startswith("--vf-add="))
            self.assertTrue(vf.startswith("--vf-add=@svp-input:lavfi="))
            self.assertNotIn(":buffered-frames=", vf)
            self.assertNotIn(":concurrent-frames=", vf)
            token = vf.split(":user-data=", 1)[1]
            length, token = token[1:].split("%", 1)
            self.assertEqual(int(length), len(token))
            payload = decoded(base64.urlsafe_b64decode(token))
            self.assertEqual(payload["plugins"], str(plugins.resolve()))
            self.assertEqual(payload["fps"], "360")
            self.assertNotIn(".app", vf)

    def test_missing_plugins_fail_before_player_execution(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            movie = root / "local movie.mkv"
            movie.write_bytes(b"movie")
            with self.assertRaises(ValueError):
                policy.build_command("mpv", movie, ROOT / "player" / "graph.vpy", root / "missing", policy.DEFAULT_SETTINGS)

    def test_quoted_tilde_plugin_directory_matches_the_validated_payload_path(self) -> None:
        with tempfile.TemporaryDirectory(prefix="quoted plugin path ") as temp:
            root = Path(temp)
            movie = root / "movie.mkv"
            movie.write_bytes(b"movie")
            plugins = root / "native plugins"
            plugins.mkdir()
            for name in policy.PLUGIN_NAMES:
                (plugins / name).write_bytes(b"plugin")
            quoted_plugins = "~/" + os.path.relpath(plugins, Path.home())
            argv = policy.build_command("mpv", movie, ROOT / "player" / "graph.vpy", quoted_plugins, policy.DEFAULT_SETTINGS)
            vf = next(arg for arg in argv if arg.startswith("--vf-add="))
            token = vf.split(":user-data=", 1)[1].split("%", 2)[2]
            payload = policy.decode_payload(token)
            self.assertEqual(payload["plugins"], str(plugins.resolve()))

    def test_time_bounds_are_forwarded_and_invalid_durations_are_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            movie = Path(temp) / "movie.mp4"
            movie.write_bytes(b"movie")
            plugins = Path(temp)
            for name in policy.PLUGIN_NAMES:
                (plugins / name).write_bytes(b"plugin")
            arguments = ("mpv", movie, ROOT / "player" / "graph.vpy", plugins, policy.DEFAULT_SETTINGS)
            argv = policy.build_command(*arguments, start=10.5, duration=7200)
            self.assertIn("--start=10.5", argv)
            self.assertIn("--length=7200", argv)
            for duration in (0, -1, float("inf"), True):
                with self.subTest(duration=duration), self.assertRaises(ValueError):
                    policy.build_command(*arguments, duration=duration)

    def test_remote_protocol_sources_and_stdin_are_forwarded_verbatim_to_fake_player(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            for name in policy.PLUGIN_NAMES:
                (root / name).write_bytes(b"plugin")
            for source in ("https://example.invalid/movie name.mkv?token=a%2Fb#part", "ytdl://example.invalid/watch?v=test", "av://lavfi:testsrc", "fd://3", "-"):
                with self.subTest(source=source):
                    command = policy.build_command("fake-mpv", source, ROOT / "player" / "graph.vpy", root, {})
                    expected_tail = ["--", source]
                    self.assertEqual(command[-2:], expected_tail)

    def test_explicit_buffer_controls_reach_only_the_vapoursynth_suboptions(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            movie = root / "movie.mkv"
            movie.write_bytes(b"movie")
            for name in policy.PLUGIN_NAMES:
                (root / name).write_bytes(b"plugin")
            command = policy.build_command("fake-mpv", movie, ROOT / "player" / "graph.vpy", root, {"buffered_frames": 12, "concurrent_frames": 6})
            vf = next(arg for arg in command if arg.startswith("--vf-add="))
            self.assertIn(":buffered-frames=12:concurrent-frames=6:", vf)

    def test_cli_help_needs_no_runtime_or_plugins(self) -> None:
        completed = subprocess.run([sys.executable, "-B", str(ROOT / "player" / "launch.py"), "--help"], capture_output=True, text=True)
        self.assertEqual(completed.returncode, 0)
        self.assertIn("--plugin-dir", completed.stdout)
        self.assertNotIn("--profile", completed.stdout)


if __name__ == "__main__":
    unittest.main()
