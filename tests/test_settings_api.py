from fractions import Fraction
import sys
from unittest.mock import patch
import json
from pathlib import Path
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]


sys.path.insert(0, str(ROOT / "player"))
import policy
import settings_api
from svp_engine import NativeOptions, Record, record, section


def decoded(encoded: str) -> Record:
    value: object = json.loads(encoded)
    return record(value, "Expected an encoded object")


class SettingsApiTests(unittest.TestCase):
    def options(self, **change: object) -> NativeOptions:
        settings = settings_api.playback_settings({"schema": 2, "interpolation": change})
        return {key: decoded(value) for key, value in policy.engine_options(settings, Fraction(24), Fraction(120), 8).items()}

    def test_profile_generation_does_not_decode_intermediate_json(self) -> None:
        document = settings_api.normalize_document({"search_radius": {"fine": -16}})
        document["interpolation"]["fi_shader"] = 22
        settings = settings_api.playback_settings(document)
        with patch.object(json, "loads", side_effect=AssertionError("unexpected decoding")):
            options = policy.engine_options(settings, 24, 120, 8)
        self.assertEqual(decoded(options["smooth"])["algo"], 22)
        self.assertEqual(section(decoded(options["analyse"]), "main", "search")["distance"], -16)

    def test_smooth_uses_the_selected_gpu_for_analysis_and_synthesis(self) -> None:
        settings = {"schema": 2, "fi_mode": 5, "fi_precision": 4, "mv_grid": 16,
                    "output_bits": 8, "scene_threshold": 12000, "gpu_device": 3}
        for gpu, expected in ((True, 3), (False, -1)):
            with self.subTest(gpu=gpu):
                options = settings_api.native_options(settings, Fraction(24000, 1001), Fraction(72000, 1001), 8, gpu=gpu)
                self.assertEqual(options["analyse"]["gpuid"], expected)
                self.assertEqual(options["smooth"]["gpuid"], expected)

    def test_saved_gpu_options_keep_the_device_and_unrelated_overrides(self) -> None:
        old = {"gpu_device": 2, "native": {"analyse": {"gpuid": 7, "fast": 1}, "smooth": {"gpu_stripe": 0}}}
        for profile in (old, {"schema": 2, "interpolation": old},
                        {"schema": 2, "interpolation": old, "legacy": {"controls": old, "settings": old}}):
            with self.subTest(profile=profile):
                document = settings_api.decode_document(json.dumps(profile).encode())
                options = settings_api.native_options(settings_api.playback_settings(document), 24, 72, 8)
                self.assertEqual(options["analyse"]["gpuid"], 2)
                self.assertEqual(options["smooth"]["gpuid"], 2)
                self.assertEqual(options["analyse"]["fast"], 1)
                self.assertNotIn("gpu_stripe", options["smooth"])

    def test_invalid_gpu_stripe_never_replaces_saved_settings(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "settings.json"
            document = settings_api.default_document()
            settings_api.save_document(path, document)
            original = path.read_bytes()
            for stage in ("analyse", "smooth"):
                controls = document["interpolation"]["native"][stage]
                for value in (0, -1, 1.5, 4294967296, True, "2"):
                    with self.subTest(stage=stage, value=value):
                        controls["gpu_stripe"] = value
                        with self.assertRaisesRegex(ValueError, "gpu_stripe"):
                            settings_api.save_document(path, document)
                        self.assertEqual(path.read_bytes(), original)
                controls.pop("gpu_stripe")

    def test_gpu_stripe_preserves_valid_sizes_in_either_stage(self) -> None:
        for stage in ("analyse", "smooth"):
            for value in (None, 1, 2.0, 4294967295):
                with self.subTest(stage=stage, value=value):
                    options = self.options(native={stage: {"gpu_stripe": value}})
                    self.assertEqual(options[stage]["gpu_stripe"], value)

    def test_exact_and_fast_level_are_shared_playback_controls(self) -> None:
        fields = [field for field in settings_api.describe_settings()["fields"] if field["group"] == "Playback"]
        paths = tuple(field["path"] for field in fields)
        self.assertEqual(paths, ("playback.rate", "playback.fps", "playback.exact", "playback.fast_level"))
        self.assertEqual((fields[2]["label"], fields[2]["kind"]), ("Exact", "boolean"))
        self.assertEqual((fields[3]["label"], fields[3]["kind"]), ("Fast level", "choice"))
        levels = tuple((option["value"], option["label"]) for option in fields[3]["options"])
        self.assertEqual(levels, ((0, "Off"), (1, "1"), (2, "2"), (3, "3")))

    def test_exact_and_fast_change_only_their_native_options(self) -> None:
        presets: tuple[Record, ...] = ({}, {"fi_mode": 5, "fi_precision": 4, "mv_grid": 16, "output_bits": 8})
        for preset in presets:
            for backend in ("cpu", "gpu"):
                baseline = self.options(**preset, backend=backend)
                self.assertIs(baseline["analyse"].pop("exact"), True)
                for exact in (False, True):
                    for fast in range(4):
                        with self.subTest(preset=preset, backend=backend, exact=exact, fast=fast):
                            native = {"super": {"fast": fast}, "analyse": {"fast": fast, "exact": exact}, "smooth": {"fast": fast}}
                            options = self.options(**preset, backend=backend, native=native)
                            self.assertIs(options["analyse"].pop("exact"), exact)
                            levels = tuple(options[stage].pop("fast") for stage in ("super", "analyse", "smooth"))
                            self.assertEqual(levels, (fast, fast, fast))
                            self.assertEqual(options, baseline)

    def test_graph_uses_saved_document_snapshot_from_player(self) -> None:
        document = settings_api.default_document()
        document["playback"] = {"rate": "fixed", "fps": "72"}
        document["interpolation"]["native"]["analyse"]["exact"] = False
        raw = json.dumps(document)
        document["playback"]["fps"] = "120"
        snapshot = {"schema": 2, "plugins": "/local/plugins", "document": raw, "attempt": 7}
        payload = policy.decode_payload(json.dumps(snapshot))
        self.assertEqual(payload["attempt"], 7)
        self.assertEqual(payload["plugins"], "/local/plugins")
        self.assertEqual(payload["fps"], "72")
        self.assertIs(payload["settings"]["native"]["analyse"]["exact"], False)

    def test_graph_rejects_duplicate_fields_in_player_document(self) -> None:
        payload = {"schema": 2, "plugins": "/local/plugins", "document": '{"schema":2,"schema":1}', "attempt": 1}
        with self.assertRaisesRegex(ValueError, "Duplicate settings key"):
            policy.decode_payload(json.dumps(payload))

    def test_graph_rejects_malformed_nested_native_sections(self) -> None:
        for smooth, field in (({"mask": []}, "mask"), ({"scene": {"limits": 1}}, "limits")):
            document = {"schema": 2, "interpolation": {"native": {"smooth": smooth}}}
            payload = {"schema": 2, "plugins": "/local/plugins", "document": json.dumps(document), "attempt": 1}
            with self.subTest(field=field), self.assertRaisesRegex(ValueError, field):
                policy.decode_payload(json.dumps(payload))

    def test_defaults_are_independent_and_preferences_survive_save(self) -> None:
        first = settings_api.default_document()
        first["preferences"]["after_start"] = "menu_bar"
        expected_preferences = {"new_files": "append", "after_start": "quit_app"}
        self.assertEqual(settings_api.default_document()["preferences"], expected_preferences)
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "nested" / "settings.json"
            saved = settings_api.save_document(path, first)
            self.assertEqual(settings_api.load_document(path), saved)
            self.assertEqual(saved["preferences"]["after_start"], "menu_bar")
            contents = tuple(path.parent.iterdir())
            self.assertEqual(contents, (path,))

    def test_saved_playback_profiles_are_discarded_without_resetting_other_values(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "settings.json"
            for profile in ("auto", "smooth", "original"):
                with self.subTest(profile=profile):
                    document = settings_api.default_document()
                    document["interpolation"]["fi_precision"] = 4
                    document["preferences"]["after_start"] = "keep_open"
                    stored = {**document, "playback": {"profile": profile, "rate": "fixed", "fps": "144"}}
                    path.write_text(json.dumps(stored))
                    loaded = settings_api.load_document(path)
                    expected_playback = {"rate": "fixed", "fps": "144"}
                    self.assertEqual(loaded["playback"], expected_playback)
                    self.assertEqual(loaded["interpolation"]["fi_precision"], 4)
                    self.assertEqual(loaded["preferences"]["after_start"], "keep_open")
                    self.assertEqual(settings_api.save_document(path, loaded), decoded(path.read_text()))
            paths = [field["path"] for field in settings_api.describe_settings()["fields"]]
            self.assertNotIn("playback.profile", paths)

    def test_invalid_save_preserves_existing_settings(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "settings.json"
            settings_api.save_document(path, settings_api.default_document())
            before = path.read_bytes()
            invalid = settings_api.default_document()
            invalid["interpolation"]["fi_precision"] = 3
            with self.assertRaises(ValueError):
                settings_api.save_document(path, invalid)
            self.assertEqual(path.read_bytes(), before)

    def test_invalid_native_combination_is_rejected_before_settings_are_written(self) -> None:
        document = settings_api.default_document()
        document["interpolation"]["native"]["super"]["full"] = False
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "settings.json"
            with self.assertRaisesRegex(ValueError, "reduced super"):
                settings_api.save_document(path, document)
            self.assertFalse(path.exists())

    def test_save_rejects_an_oversized_serialization_without_replacing_settings(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "settings.json"
            document = settings_api.default_document()
            settings_api.save_document(path, document)
            before = path.read_bytes()
            document["interpolation"]["native"]["smooth"]["custom_values"] = [0] * 16500
            with self.assertRaisesRegex(ValueError, "Settings document is too large"):
                settings_api.save_document(path, document)
            self.assertEqual(path.read_bytes(), before)
            contents = tuple(path.parent.iterdir())
            self.assertEqual(contents, (path,))

    def test_legacy_custom_settings_roundtrip_without_changing_native_options(self) -> None:
        legacy = {"shader": 22, "decrease_grid_step": 2, "search_radius": {"fine": -16}, "native": {"analyse": {"main": {"penalty": {"lambda": 2.5}}}}}
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "settings.json"
            path.write_text(json.dumps(legacy))
            migrated = settings_api.load_document(path)
            settings_api.save_document(path, migrated)
            migrated = settings_api.load_document(path)
        actual = policy.engine_options(settings_api.playback_settings(migrated), Fraction(24), Fraction(120), 8)
        expected = policy.engine_options(legacy, Fraction(24), Fraction(120), 8)
        self.assertEqual(actual, expected)
        self.assertEqual(settings_api.playback_settings(migrated)["dither"], "ordered")

    def test_editing_legacy_behavior_keeps_its_interpolation_untouched(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "settings.json"
            path.write_text('{"motion_grid":{"block":4},"native":{"smooth":{"mask":{"cover":17}}}}')
            document = settings_api.load_document(path)
        document["preferences"]["new_files"] = "ask"
        settings = settings_api.playback_settings(document)
        if settings["schema"] != 1:
            self.fail("Legacy settings expected")
        self.assertEqual(settings["motion_grid"]["block"], 4)
        self.assertEqual(section(settings["native"]["smooth"], "mask")["cover"], 17)

    def test_legacy_custom_refinement_is_explicit_and_can_be_disabled(self) -> None:
        legacy = {"decrease_grid_step": 2, "native": {"smooth": {"mask": {"cover": 17}}}}
        document = settings_api.normalize_document(legacy)
        self.assertEqual(document["interpolation"]["mv_refine"], "legacy")
        self.assertEqual(policy.engine_options(settings_api.playback_settings(document), 24, 120, 8), policy.engine_options(legacy, 24, 120, 8))
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "settings.json"
            for threshold, expected in (("200", [{"thsad": 200}]), ("0", []), (200, [{"thsad": 200}]), (0, [])):
                change = {**document["interpolation"], "mv_refine": threshold}
                document = settings_api.save_document(path, {**document, "interpolation": change})
                document = settings_api.load_document(path)
                options = {key: decoded(value) for key, value in policy.engine_options(settings_api.playback_settings(document), 24, 120, 8).items()}
                self.assertEqual(options["analyse"]["refine"], expected)
                self.assertEqual(section(options["smooth"], "mask")["cover"], 17)

    def test_legacy_custom_radius_can_be_replaced_by_an_ordinary_preset(self) -> None:
        legacy = {"search_radius": {"fine": -16, "coarse": -48}, "native": {"analyse": {"main": {"penalty": {"lambda": 2.5}, "search": {"coarse": {"bad": {"range": 12}}}}}, "smooth": {"mask": {"cover": 17}}}}
        document = settings_api.normalize_document(legacy)
        self.assertEqual(document["interpolation"]["mv_radius"], "legacy")
        self.assertEqual(policy.engine_options(settings_api.playback_settings(document), 24, 120, 8), policy.engine_options(legacy, 24, 120, 8))
        document["interpolation"]["mv_radius"] = 2
        options = {key: decoded(value) for key, value in policy.engine_options(settings_api.playback_settings(document), 24, 120, 8).items()}
        search = section(options["analyse"], "main", "search")
        coarse = section(search, "coarse")
        self.assertEqual((search["type"], search["distance"]), (2, -4))
        self.assertEqual((coarse["type"], coarse["distance"], coarse["satd"]), (4, -8, True))
        self.assertEqual(section(coarse, "bad")["range"], 12)
        self.assertEqual(section(options["analyse"], "main", "penalty")["lambda"], 2.5)
        self.assertEqual(section(options["smooth"], "mask")["cover"], 17)

    def test_equivalent_legacy_refinement_and_radius_display_their_real_values(self) -> None:
        legacy = {"search_radius": {"fine": -4, "coarse": -6}, "native": {"analyse": {"refine": [{"thsad": 75}], "main": {"search": {"type": 2, "coarse": {"type": 2, "satd": False}}}}}}
        document = settings_api.normalize_document(legacy)
        self.assertEqual(document["interpolation"]["mv_refine"], 75)
        self.assertEqual(document["interpolation"]["mv_radius"], 0)
        document["interpolation"]["mv_refine"] = 0
        options = policy.engine_options(settings_api.playback_settings(document), 24, 120, 8)
        self.assertEqual(decoded(options["analyse"])["refine"], list[Record]())

    def test_legacy_control_values_require_a_preservation_payload(self) -> None:
        for key in ("mv_refine", "mv_radius"):
            document = {"schema": 2, "interpolation": {key: "legacy"}}
            with self.assertRaisesRegex(ValueError, "Legacy"):
                settings_api.playback_settings(document)

    def test_descriptors_explain_explicit_legacy_controls(self) -> None:
        fields = {item["path"]: item for item in settings_api.describe_settings()["fields"]}
        self.assertEqual(fields["interpolation.mv_refine"]["kind"], "text")
        self.assertIn("legacy", fields["interpolation.mv_refine"]["help"].lower())
        radii = [item["value"] for item in fields["interpolation.mv_radius"]["options"]]
        self.assertIn("legacy", radii)

    def test_all_five_interpolation_modes_map_to_correct_native_modes(self) -> None:
        for mode, native_mode, limits in ((1, 2, (1600, 2800)), (2, 3, (0, 0)), (3, 1, (1600, 2800)), (4, 3, (1600, 2800)), (5, 0, (1600, 2800))):
            with self.subTest(mode=mode):
                scene = section(self.options(fi_mode=mode)["smooth"], "scene")
                thresholds = section(scene, "limits")
                self.assertEqual(scene["mode"], native_mode)
                self.assertEqual((thresholds["m1"], thresholds["m2"]), limits)

    def test_minimum_artifacts_mode_degrades_for_ratios_below_two(self) -> None:
        document = settings_api.default_document()
        document["interpolation"]["fi_mode"] = 1
        options = policy.engine_options(settings_api.playback_settings(document), Fraction(60), Fraction(100), 8)
        self.assertEqual(section(decoded(options["smooth"]), "scene")["mode"], 1)
        almost_two = policy.engine_options(settings_api.playback_settings(document), Fraction(10000), Fraction(19995), 8)
        self.assertEqual(section(decoded(almost_two["smooth"]), "scene")["mode"], 1)

    def test_coarse_width_automatic_sentinel_keeps_the_official_default(self) -> None:
        self.assertEqual(section(self.options(mv_coarsewidth=0)["analyse"], "main", "search", "coarse")["width"], 1050)
        self.assertEqual(section(self.options(mv_coarsewidth=530)["analyse"], "main", "search", "coarse")["width"], 530)

    def test_no_advertised_shader_falls_through_to_frame_copy(self) -> None:
        field = next(field for field in settings_api.describe_settings()["fields"] if field["path"] == "interpolation.fi_shader")
        shaders = tuple(option["value"] for option in field["options"])
        self.assertEqual(shaders, (1, 2, 10, 11, 13, 21, 22, 23))
        for shader in range(90, 101):
            with self.subTest(shader=shader), self.assertRaises(ValueError):
                self.options(fi_shader=shader)

    def test_retired_shaders_in_saved_profiles_recover_to_supported_default(self) -> None:
        for profile in ({"shader": 90}, {"schema": 2, "interpolation": {"fi_shader": 98}},
                        {"schema": 2, "interpolation": {"native": {"smooth": {"algo": 100}}}}):
            raw = json.dumps(profile).encode()
            with self.subTest(profile=profile):
                document = settings_api.decode_document(raw)
                options = policy.engine_options(settings_api.playback_settings(document), 24, 60, 8)
                self.assertEqual(decoded(options["smooth"])["algo"], 23)

    def test_shader_adjusts_vector_direction_and_cpu_block_mode(self) -> None:
        self.assertEqual(self.options(fi_shader=1)["analyse"]["vectors"], 2)
        options = self.options(fi_shader=10, backend="cpu")
        self.assertEqual(options["smooth"]["algo"], 11)
        self.assertTrue(options["smooth"]["block"])
        self.assertFalse(self.options(fi_shader=10)["smooth"]["block"])

    def test_nine_grid_steps_use_official_block_overlap_pairs(self) -> None:
        for step, block, overlap in ((32, 32, 0), (28, 32, 1), (24, 32, 2), (16, 16, 0), (14, 16, 1), (12, 16, 2), (8, 8, 0), (7, 8, 1), (6, 8, 2)):
            with self.subTest(step=step):
                expected_block = {"w": block, "h": block, "overlap": overlap}
                self.assertEqual(self.options(mv_grid=step)["analyse"]["block"], expected_block)

    def test_refinement_is_one_threshold_stage_not_a_stage_count(self) -> None:
        expected_refine = [{"thsad": 150}]
        self.assertEqual(self.options(mv_grid=7, mv_refine=150)["analyse"]["refine"], expected_refine)
        self.assertEqual(section(self.options(mv_grid=7, mv_refine=150)["analyse"], "block")["overlap"], 0)
        self.assertEqual(section(self.options(mv_grid=7, mv_refine=150, backend="cpu")["analyse"], "block")["overlap"], 0)

    def test_fast_precision_uses_reduced_super_and_no_finest_search(self) -> None:
        options = self.options(fi_precision=0)
        self.assertEqual(options["super"]["pel"], 1)
        self.assertFalse(options["super"]["full"])
        self.assertEqual(section(options["analyse"], "main", "search")["distance"], 0)
        regular = self.options(fi_precision=2)
        self.assertEqual(section(regular["analyse"], "main", "search")["type"], 2)
        self.assertEqual(section(regular["analyse"], "main", "search")["distance"], -4)

    def test_radius_variants_control_type_range_and_satd(self) -> None:
        for radius, kind, distance, satd in ((0, 2, -6, False), (1, 2, -6, True), (2, 4, -8, True), (3, 4, -12, True)):
            with self.subTest(radius=radius):
                coarse = section(self.options(mv_radius=radius)["analyse"], "main", "search", "coarse")
                self.assertEqual((coarse["type"], coarse["distance"], coarse["satd"]), (kind, distance, satd))

    def test_wide_search_has_all_four_native_variants(self) -> None:
        for wide, sad, distance in ((0, 1000, 0), (1, 1000, -24), (2, 2000, 24), (3, 2000, -24)):
            with self.subTest(wide=wide):
                expected_bad = {"sad": sad, "range": distance}
                self.assertEqual(section(self.options(mv_wide=wide)["analyse"], "main", "search", "coarse")["bad"], expected_bad)

    def test_scene_changes_and_masking_reach_the_correct_native_fields(self) -> None:
        options = self.options(fi_scene_changes=0, fi_masking=20, fi_shader=23)
        self.assertTrue(section(options["smooth"], "scene")["blend"])
        self.assertEqual(section(options["smooth"], "mask")["area"], 20)
        self.assertEqual(section(options["smooth"], "mask")["cover"], 80)
        self.assertEqual(section(self.options(fi_shader=11)["smooth"], "mask")["cover"], 100)

    def test_rate_modes_resolve_against_source_or_monitor(self) -> None:
        document = settings_api.default_document()
        for mode, display, expected in (("monitor_half", 240, Fraction(120)), ("monitor_third", 240, Fraction(80)), ("source_2_5", 0, Fraction(60)), ("source_5", 0, Fraction(120))):
            with self.subTest(mode=mode):
                document["playback"]["rate"] = mode
                self.assertEqual(policy.select_rate(Fraction(24), display, settings_api.rate_argument(document)), expected)
        document["playback"] = {"rate": "fixed", "fps": "120000/1001"}
        self.assertEqual(settings_api.rate_argument(document), "120000/1001")
        with self.assertRaises(ValueError):
            policy.select_rate(Fraction(2000000000), 0, "source*2")

    def test_unused_scene_controls_are_disabled_but_round_trip(self) -> None:
        document = settings_api.default_document()
        controls = {"scene_blocks13": 7, "scene_ignore": 12}
        document["interpolation"]["scene_blocks13"] = controls["scene_blocks13"]
        document["interpolation"]["scene_ignore"] = controls["scene_ignore"]
        descriptors = {field["path"]: field for field in settings_api.describe_settings()["fields"]}
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "settings.json"
            settings_api.save_document(path, document)
            loaded = settings_api.load_document(path)
        for key, value in controls.items():
            self.assertFalse(descriptors["interpolation." + key]["supported"])
            self.assertEqual(loaded["interpolation"].get(key), value)
        self.assertTrue(descriptors["interpolation.scene_blocks"]["supported"])

    def test_metadata_contains_controls_and_honest_limitations(self) -> None:
        description = settings_api.describe_settings()
        paths = {field["path"]: field for field in description["fields"]}
        for key in ("fi_mode", "fi_shader", "fi_masking", "fi_precision", "mv_grid", "mv_refine", "mv_radius", "mv_wide", "mv_coarsewidth", "fi_scene_changes", "fi_duplicates"):
            self.assertIn("interpolation." + key, paths)
        self.assertIn("preferences.after_start", paths)
        self.assertIn("playback.rate", paths)
        self.assertTrue(description["limitations"])
        self.assertIn("factory", " ".join(description["limitations"]).lower())

    def test_automatic_depth_uses_the_effective_migrated_precision(self) -> None:
        for old_pel, new_pel, expected in ((4, None, 8), (4, 2, 10), (2, 4, 8)):
            with self.subTest(old=old_pel, new=new_pel):
                document = settings_api.normalize_document({
                    "backend": "cpu", "motion_precision": 2, "native": {"super": {"pel": old_pel}},
                })
                document["interpolation"]["output_bits"] = "auto"
                if new_pel:
                    document["interpolation"]["native"]["super"]["pel"] = new_pel
                settings = settings_api.playback_settings(document)
                bits = settings_api.synthesis_bits(settings, 1920, 1080, 10, Fraction(60))
                self.assertEqual(bits, expected)
                options = settings_api.native_options(settings, 24, 60, bits)
                self.assertEqual(options["super"]["pel"], new_pel or old_pel)

    def test_native_half_pixel_can_override_quarter_pixel_at_ten_bits(self) -> None:
        settings = {"schema": 2, "backend": "cpu", "fi_precision": 4, "native": {"super": {"pel": 2}}}
        bits = settings_api.synthesis_bits(settings, 1920, 1080, 10, Fraction(60))
        self.assertEqual(bits, 10)
        self.assertEqual(settings_api.native_options(settings, 24, 60, bits)["super"]["pel"], 2)

    def test_automatic_depth_respects_cpu_precision_and_backend_override(self) -> None:
        document = settings_api.default_document()
        document["interpolation"]["backend"] = "cpu"
        document["interpolation"]["fi_precision"] = 4
        with tempfile.TemporaryDirectory() as folder:
            saved = settings_api.save_document(Path(folder) / "settings.json", document)
        settings = settings_api.playback_settings(saved)
        size = (1920, 1080, 10, Fraction(60))
        self.assertEqual(settings_api.synthesis_bits(settings, *size), 8)
        self.assertEqual(settings_api.synthesis_bits(settings, *size, gpu=True), 10)
        if settings["schema"] != 2:
            self.fail("Current settings expected")
        settings["backend"] = "gpu"
        self.assertEqual(settings_api.synthesis_bits(settings, *size, gpu=False), 8)
        settings["backend"] = "cpu"
        settings["fi_precision"] = 2
        self.assertEqual(settings_api.synthesis_bits(settings, *size), 10)
        settings["native"]["super"]["pel"] = 4
        self.assertEqual(settings_api.synthesis_bits(settings, *size), 8)
        settings["output_bits"] = 10
        with self.assertRaisesRegex(ValueError, "High-depth CPU"):
            settings_api.native_options(settings, 24, 60, 10)

    def test_automatic_depth_uses_a_documented_pixel_budget_without_changing_analysis(self) -> None:
        settings = settings_api.playback_settings(settings_api.default_document())
        for width, height, rate, expected in ((3840, 2160, 60, 10), (3840, 2160, 120, 8), (1920, 1080, 240, 10)):
            self.assertEqual(settings_api.synthesis_bits(settings, width, height, 10, Fraction(rate)), expected)
        if settings["schema"] != 2:
            self.fail("Current settings expected")
        settings["limit_10bit"] = 1000
        self.assertEqual(settings_api.synthesis_bits(settings, 3840, 2160, 10, Fraction(240)), 10)

    def test_editing_a_legacy_shader_preserves_custom_search_and_conversion(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "settings.json"
            path.write_text('{"search_radius":{"fine":-16},"native":{"smooth":{"mask":{"cover":17}}}}')
            document = settings_api.load_document(path)
        document["interpolation"]["fi_shader"] = 22
        settings = settings_api.playback_settings(document)
        options = {key: decoded(value) for key, value in policy.engine_options(settings, Fraction(24), Fraction(120), 8).items()}
        self.assertEqual(options["smooth"]["algo"], 22)
        self.assertEqual(section(options["analyse"], "main", "search")["distance"], -16)
        self.assertEqual(section(options["smooth"], "mask")["cover"], 17)

    def test_text_buffer_controls_are_normalized_and_numeric_choices_are_strict(self) -> None:
        controls: Record = {"buffered_frames": "8"}
        document = {"schema": 2, "interpolation": controls}
        self.assertEqual(settings_api.playback_settings(document)["buffered_frames"], 8)
        controls["fi_mode"] = 3.0
        with self.assertRaises(ValueError):
            settings_api.playback_settings(document)

    def test_unknown_fields_and_invalid_preferences_are_rejected(self) -> None:
        for section, key, value in (("preferences", "after_start", "daemon"), ("preferences", "new_files", "delete"), ("playback", "rate", "hardware_auto"), ("interpolation", "mv_wide", 4), ("interpolation", "typo", 1)):
            with self.subTest(section=section, key=key):
                document = {"schema": 2, section: {key: value}}
                with self.assertRaises(ValueError):
                    settings_api.playback_settings(document)


if __name__ == "__main__":
    unittest.main()
