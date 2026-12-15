import copy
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


class SettingsApiTests(unittest.TestCase):
    def options(self, **change):
        document = settings_api.default_document()
        document["interpolation"].update(change)
        return {key: json.loads(value) for key, value in policy.engine_options(settings_api.playback_settings(document), Fraction(24), Fraction(120), 8).items()}

    def test_profile_generation_does_not_decode_intermediate_json(self):
        document = settings_api.normalize_document({"search_radius": {"fine": -16}})
        document["interpolation"]["fi_shader"] = 22
        settings = settings_api.playback_settings(document)
        with patch.object(json, "loads", side_effect=AssertionError("unexpected decoding")):
            options = policy.engine_options(settings, 24, 120, 8)
        self.assertEqual(json.loads(options["smooth"])["algo"], 22)
        self.assertEqual(json.loads(options["analyse"])["main"]["search"]["distance"], -16)

    def test_exact_and_fast_level_are_shared_playback_controls(self):
        fields = [field for field in settings_api.describe_settings()["fields"] if field["group"] == "Playback"]
        self.assertEqual([field["path"] for field in fields], ["playback.rate", "playback.fps", "playback.exact", "playback.fast_level"])
        self.assertEqual((fields[2]["label"], fields[2]["kind"]), ("Exact", "boolean"))
        self.assertEqual((fields[3]["label"], fields[3]["kind"]), ("Fast level", "choice"))
        self.assertEqual([(option["value"], option["label"]) for option in fields[3]["options"]], [(0, "Off"), (1, "1"), (2, "2"), (3, "3")])

    def test_exact_and_fast_change_only_their_native_options(self):
        presets = ({}, {"fi_mode": 5, "fi_precision": 4, "mv_grid": 16, "output_bits": 8})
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
                            self.assertEqual([options[stage].pop("fast") for stage in ("super", "analyse", "smooth")], [fast] * 3)
                            self.assertEqual(options, baseline)

    def test_graph_uses_saved_document_snapshot_from_player(self):
        document = settings_api.default_document()
        document["playback"].update(rate="fixed", fps="72")
        document["interpolation"]["native"]["analyse"]["exact"] = False
        raw = json.dumps(document)
        document["playback"]["fps"] = "120"
        payload = policy.decode_payload(json.dumps({"schema": 2, "plugins": "/local/plugins", "document": raw, "attempt": 7}))
        self.assertEqual(payload["attempt"], 7)
        self.assertEqual(payload["plugins"], "/local/plugins")
        self.assertEqual(payload["fps"], "72")
        self.assertIs(payload["settings"]["native"]["analyse"]["exact"], False)

    def test_graph_rejects_duplicate_fields_in_player_document(self):
        payload = {"schema": 2, "plugins": "/local/plugins", "document": '{"schema":2,"schema":1}', "attempt": 1}
        with self.assertRaisesRegex(ValueError, "Duplicate settings key"):
            policy.decode_payload(json.dumps(payload))

    def test_defaults_are_independent_and_preferences_survive_save(self):
        first = settings_api.default_document()
        first["preferences"]["after_start"] = "menu_bar"
        self.assertEqual(settings_api.default_document()["preferences"], {"new_files": "append", "after_start": "quit_app"})
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "nested" / "settings.json"
            saved = settings_api.save_document(path, first)
            self.assertEqual(settings_api.load_document(path), saved)
            self.assertEqual(saved["preferences"]["after_start"], "menu_bar")
            self.assertEqual(list(path.parent.iterdir()), [path])

    def test_saved_playback_profiles_are_discarded_without_resetting_other_values(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "settings.json"
            for profile in ("auto", "smooth", "original"):
                with self.subTest(profile=profile):
                    document = settings_api.default_document()
                    document["playback"] = {"profile": profile, "rate": "fixed", "fps": "144"}
                    document["interpolation"]["fi_precision"] = 4
                    document["preferences"]["after_start"] = "keep_open"
                    path.write_text(json.dumps(document))
                    loaded = settings_api.load_document(path)
                    self.assertEqual(loaded["playback"], {"rate": "fixed", "fps": "144"})
                    self.assertEqual(loaded["interpolation"]["fi_precision"], 4)
                    self.assertEqual(loaded["preferences"]["after_start"], "keep_open")
                    self.assertEqual(settings_api.save_document(path, loaded), json.loads(path.read_text()))
            self.assertNotIn("playback.profile", [field["path"] for field in settings_api.describe_settings()["fields"]])

    def test_invalid_save_preserves_existing_settings(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "settings.json"
            settings_api.save_document(path, settings_api.default_document())
            before = path.read_bytes()
            invalid = settings_api.default_document()
            invalid["interpolation"]["fi_precision"] = 3
            with self.assertRaises(ValueError):
                settings_api.save_document(path, invalid)
            self.assertEqual(path.read_bytes(), before)

    def test_invalid_native_combination_is_rejected_before_settings_are_written(self):
        document = settings_api.default_document()
        document["interpolation"]["native"]["super"]["full"] = False
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "settings.json"
            with self.assertRaisesRegex(ValueError, "reduced super"):
                settings_api.save_document(path, document)
            self.assertFalse(path.exists())

    def test_save_rejects_an_oversized_serialization_without_replacing_settings(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "settings.json"
            document = settings_api.default_document()
            settings_api.save_document(path, document)
            before = path.read_bytes()
            document["interpolation"]["native"]["smooth"]["custom_values"] = [0] * 16500
            with self.assertRaisesRegex(ValueError, "Settings document is too large"):
                settings_api.save_document(path, document)
            self.assertEqual(path.read_bytes(), before)
            self.assertEqual(list(path.parent.iterdir()), [path])

    def test_legacy_custom_settings_roundtrip_without_changing_native_options(self):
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

    def test_editing_legacy_behavior_keeps_its_interpolation_untouched(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "settings.json"
            path.write_text('{"motion_grid":{"block":4},"native":{"smooth":{"mask":{"cover":17}}}}')
            document = settings_api.load_document(path)
        document["preferences"]["new_files"] = "ask"
        settings = settings_api.playback_settings(document)
        self.assertEqual(settings["motion_grid"]["block"], 4)
        self.assertEqual(settings["native"]["smooth"]["mask"]["cover"], 17)

    def test_legacy_custom_refinement_is_explicit_and_can_be_disabled(self):
        legacy = {"decrease_grid_step": 2, "native": {"smooth": {"mask": {"cover": 17}}}}
        document = settings_api.normalize_document(legacy)
        self.assertEqual(document["interpolation"]["mv_refine"], "legacy")
        self.assertEqual(policy.engine_options(settings_api.playback_settings(document), 24, 120, 8), policy.engine_options(legacy, 24, 120, 8))
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "settings.json"
            for threshold, expected in (("200", [{"thsad": 200}]), ("0", []), (200, [{"thsad": 200}]), (0, [])):
                document["interpolation"]["mv_refine"] = threshold
                document = settings_api.save_document(path, document)
                document = settings_api.load_document(path)
                options = {key: json.loads(value) for key, value in policy.engine_options(settings_api.playback_settings(document), 24, 120, 8).items()}
                self.assertEqual(options["analyse"]["refine"], expected)
                self.assertEqual(options["smooth"]["mask"]["cover"], 17)

    def test_legacy_custom_radius_can_be_replaced_by_an_ordinary_preset(self):
        legacy = {"search_radius": {"fine": -16, "coarse": -48}, "native": {"analyse": {"main": {"penalty": {"lambda": 2.5}, "search": {"coarse": {"bad": {"range": 12}}}}}, "smooth": {"mask": {"cover": 17}}}}
        document = settings_api.normalize_document(legacy)
        self.assertEqual(document["interpolation"]["mv_radius"], "legacy")
        self.assertEqual(policy.engine_options(settings_api.playback_settings(document), 24, 120, 8), policy.engine_options(legacy, 24, 120, 8))
        document["interpolation"]["mv_radius"] = 2
        options = {key: json.loads(value) for key, value in policy.engine_options(settings_api.playback_settings(document), 24, 120, 8).items()}
        search = options["analyse"]["main"]["search"]
        self.assertEqual((search["type"], search["distance"]), (2, -4))
        self.assertEqual((search["coarse"]["type"], search["coarse"]["distance"], search["coarse"]["satd"]), (4, -8, True))
        self.assertEqual(search["coarse"]["bad"]["range"], 12)
        self.assertEqual(options["analyse"]["main"]["penalty"]["lambda"], 2.5)
        self.assertEqual(options["smooth"]["mask"]["cover"], 17)

    def test_equivalent_legacy_refinement_and_radius_display_their_real_values(self):
        legacy = {"search_radius": {"fine": -4, "coarse": -6}, "native": {"analyse": {"refine": [{"thsad": 75}], "main": {"search": {"type": 2, "coarse": {"type": 2, "satd": False}}}}}}
        document = settings_api.normalize_document(legacy)
        self.assertEqual(document["interpolation"]["mv_refine"], 75)
        self.assertEqual(document["interpolation"]["mv_radius"], 0)
        document["interpolation"]["mv_refine"] = 0
        options = policy.engine_options(settings_api.playback_settings(document), 24, 120, 8)
        self.assertEqual(json.loads(options["analyse"])["refine"], [])

    def test_legacy_control_values_require_a_preservation_payload(self):
        for key in ("mv_refine", "mv_radius"):
            document = settings_api.default_document()
            document["interpolation"][key] = "legacy"
            with self.assertRaisesRegex(ValueError, "Legacy"):
                settings_api.playback_settings(document)

    def test_descriptors_explain_explicit_legacy_controls(self):
        fields = {item["path"]: item for item in settings_api.describe_settings()["fields"]}
        self.assertEqual(fields["interpolation.mv_refine"]["kind"], "text")
        self.assertIn("legacy", fields["interpolation.mv_refine"]["help"].lower())
        self.assertIn("legacy", [item["value"] for item in fields["interpolation.mv_radius"]["options"]])

    def test_all_five_interpolation_modes_map_to_correct_native_modes(self):
        for mode, native_mode, limits in ((1, 2, (1600, 2800)), (2, 3, (0, 0)), (3, 1, (1600, 2800)), (4, 3, (1600, 2800)), (5, 0, (1600, 2800))):
            with self.subTest(mode=mode):
                scene = self.options(fi_mode=mode)["smooth"]["scene"]
                self.assertEqual(scene["mode"], native_mode)
                self.assertEqual((scene["limits"]["m1"], scene["limits"]["m2"]), limits)

    def test_minimum_artifacts_mode_degrades_for_ratios_below_two(self):
        document = settings_api.default_document()
        document["interpolation"]["fi_mode"] = 1
        options = policy.engine_options(settings_api.playback_settings(document), Fraction(60), Fraction(100), 8)
        self.assertEqual(json.loads(options["smooth"])["scene"]["mode"], 1)
        almost_two = policy.engine_options(settings_api.playback_settings(document), Fraction(10000), Fraction(19995), 8)
        self.assertEqual(json.loads(almost_two["smooth"])["scene"]["mode"], 1)

    def test_coarse_width_automatic_sentinel_keeps_the_official_default(self):
        self.assertEqual(self.options(mv_coarsewidth=0)["analyse"]["main"]["search"]["coarse"]["width"], 1050)
        self.assertEqual(self.options(mv_coarsewidth=530)["analyse"]["main"]["search"]["coarse"]["width"], 530)

    def test_no_advertised_shader_falls_through_to_frame_copy(self):
        field = next(field for field in settings_api.describe_settings()["fields"] if field["path"] == "interpolation.fi_shader")
        self.assertEqual([o["value"] for o in field["options"]], [1, 2, 10, 11, 13, 21, 22, 23])
        for shader in range(90, 101):
            with self.subTest(shader=shader), self.assertRaises(ValueError):
                self.options(fi_shader=shader)

    def test_retired_shaders_in_saved_profiles_recover_to_supported_default(self):
        for profile in ({"shader": 90}, {"schema": 2, "interpolation": {"fi_shader": 98}},
                        {"schema": 2, "interpolation": {"native": {"smooth": {"algo": 100}}}}):
            raw = json.dumps(profile).encode()
            with self.subTest(profile=profile):
                document = settings_api.decode_document(raw)
                options = policy.engine_options(settings_api.playback_settings(document), 24, 60, 8)
                self.assertEqual(json.loads(options["smooth"])["algo"], 23)

    def test_shader_adjusts_vector_direction_and_cpu_block_mode(self):
        self.assertEqual(self.options(fi_shader=1)["analyse"]["vectors"], 2)
        options = self.options(fi_shader=10, backend="cpu")
        self.assertEqual(options["smooth"]["algo"], 11)
        self.assertTrue(options["smooth"]["block"])
        self.assertFalse(self.options(fi_shader=10)["smooth"]["block"])

    def test_nine_grid_steps_use_official_block_overlap_pairs(self):
        for step, block, overlap in ((32, 32, 0), (28, 32, 1), (24, 32, 2), (16, 16, 0), (14, 16, 1), (12, 16, 2), (8, 8, 0), (7, 8, 1), (6, 8, 2)):
            with self.subTest(step=step):
                self.assertEqual(self.options(mv_grid=step)["analyse"]["block"], {"w": block, "h": block, "overlap": overlap})

    def test_refinement_is_one_threshold_stage_not_a_stage_count(self):
        self.assertEqual(self.options(mv_grid=7, mv_refine=150)["analyse"]["refine"], [{"thsad": 150}])
        self.assertEqual(self.options(mv_grid=7, mv_refine=150)["analyse"]["block"]["overlap"], 0)
        self.assertEqual(self.options(mv_grid=7, mv_refine=150, backend="cpu")["analyse"]["block"]["overlap"], 0)

    def test_fast_precision_uses_reduced_super_and_no_finest_search(self):
        options = self.options(fi_precision=0)
        self.assertEqual(options["super"]["pel"], 1)
        self.assertFalse(options["super"]["full"])
        self.assertEqual(options["analyse"]["main"]["search"]["distance"], 0)
        regular = self.options(fi_precision=2)
        self.assertEqual(regular["analyse"]["main"]["search"]["type"], 2)
        self.assertEqual(regular["analyse"]["main"]["search"]["distance"], -4)

    def test_radius_variants_control_type_range_and_satd(self):
        for radius, kind, distance, satd in ((0, 2, -6, False), (1, 2, -6, True), (2, 4, -8, True), (3, 4, -12, True)):
            with self.subTest(radius=radius):
                coarse = self.options(mv_radius=radius)["analyse"]["main"]["search"]["coarse"]
                self.assertEqual((coarse["type"], coarse["distance"], coarse["satd"]), (kind, distance, satd))

    def test_wide_search_has_all_four_native_variants(self):
        for wide, sad, distance in ((0, 1000, 0), (1, 1000, -24), (2, 2000, 24), (3, 2000, -24)):
            with self.subTest(wide=wide):
                self.assertEqual(self.options(mv_wide=wide)["analyse"]["main"]["search"]["coarse"]["bad"], {"sad": sad, "range": distance})

    def test_scene_changes_and_masking_reach_the_correct_native_fields(self):
        options = self.options(fi_scene_changes=0, fi_masking=20, fi_shader=23)
        self.assertTrue(options["smooth"]["scene"]["blend"])
        self.assertEqual(options["smooth"]["mask"]["area"], 20)
        self.assertEqual(options["smooth"]["mask"]["cover"], 80)
        self.assertEqual(self.options(fi_shader=11)["smooth"]["mask"]["cover"], 100)

    def test_rate_modes_resolve_against_source_or_monitor(self):
        document = settings_api.default_document()
        for mode, display, expected in (("monitor_half", 240, Fraction(120)), ("monitor_third", 240, Fraction(80)), ("source_2_5", 0, Fraction(60)), ("source_5", 0, Fraction(120))):
            with self.subTest(mode=mode):
                document["playback"]["rate"] = mode
                self.assertEqual(policy.select_rate(Fraction(24), display, settings_api.rate_argument(document)), expected)
        document["playback"].update(rate="fixed", fps="120000/1001")
        self.assertEqual(settings_api.rate_argument(document), "120000/1001")
        with self.assertRaises(ValueError):
            policy.select_rate(Fraction(2000000000), 0, "source*2")

    def test_unused_scene_controls_are_disabled_but_round_trip(self):
        document = settings_api.default_document()
        controls = {"scene_blocks13": 7, "scene_ignore": 12}
        document["interpolation"].update(controls)
        descriptors = {field["path"]: field for field in settings_api.describe_settings()["fields"]}
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "settings.json"
            settings_api.save_document(path, document)
            loaded = settings_api.load_document(path)
        for key, value in controls.items():
            self.assertFalse(descriptors["interpolation." + key]["supported"])
            self.assertEqual(loaded["interpolation"][key], value)
        self.assertTrue(descriptors["interpolation.scene_blocks"]["supported"])

    def test_metadata_contains_controls_and_honest_limitations(self):
        description = settings_api.describe_settings()
        paths = {field["path"]: field for field in description["fields"]}
        for key in ("fi_mode", "fi_shader", "fi_masking", "fi_precision", "mv_grid", "mv_refine", "mv_radius", "mv_wide", "mv_coarsewidth", "fi_scene_changes", "fi_duplicates"):
            self.assertIn("interpolation." + key, paths)
        self.assertIn("preferences.after_start", paths)
        self.assertIn("playback.rate", paths)
        self.assertTrue(description["limitations"])
        self.assertIn("factory", " ".join(description["limitations"]).lower())

    def test_automatic_depth_uses_the_effective_migrated_precision(self):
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

    def test_native_half_pixel_can_override_quarter_pixel_at_ten_bits(self):
        settings = {"schema": 2, "backend": "cpu", "fi_precision": 4, "native": {"super": {"pel": 2}}}
        bits = settings_api.synthesis_bits(settings, 1920, 1080, 10, Fraction(60))
        self.assertEqual(bits, 10)
        self.assertEqual(settings_api.native_options(settings, 24, 60, bits)["super"]["pel"], 2)

    def test_automatic_depth_respects_cpu_precision_and_backend_override(self):
        document = settings_api.default_document()
        document["interpolation"].update(backend="cpu", fi_precision=4)
        with tempfile.TemporaryDirectory() as folder:
            saved = settings_api.save_document(Path(folder) / "settings.json", document)
        settings = settings_api.playback_settings(saved)
        size = (1920, 1080, 10, Fraction(60))
        self.assertEqual(settings_api.synthesis_bits(settings, *size), 8)
        self.assertEqual(settings_api.synthesis_bits(settings, *size, gpu=True), 10)
        settings.update(backend="gpu")
        self.assertEqual(settings_api.synthesis_bits(settings, *size, gpu=False), 8)
        settings.update(backend="cpu", fi_precision=2)
        self.assertEqual(settings_api.synthesis_bits(settings, *size), 10)
        settings["native"]["super"]["pel"] = 4
        self.assertEqual(settings_api.synthesis_bits(settings, *size), 8)
        settings["output_bits"] = 10
        with self.assertRaisesRegex(ValueError, "High-depth CPU"):
            settings_api.native_options(settings, 24, 60, 10)

    def test_automatic_depth_uses_a_documented_pixel_budget_without_changing_analysis(self):
        settings = settings_api.playback_settings(settings_api.default_document())
        for width, height, rate, expected in ((3840, 2160, 60, 10), (3840, 2160, 120, 8), (1920, 1080, 240, 10)):
            self.assertEqual(settings_api.synthesis_bits(settings, width, height, 10, Fraction(rate)), expected)
        settings["limit_10bit"] = 1000
        self.assertEqual(settings_api.synthesis_bits(settings, 3840, 2160, 10, Fraction(240)), 10)

    def test_editing_a_legacy_shader_preserves_custom_search_and_conversion(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "settings.json"
            path.write_text('{"search_radius":{"fine":-16},"native":{"smooth":{"mask":{"cover":17}}}}')
            document = settings_api.load_document(path)
        document["interpolation"]["fi_shader"] = 22
        settings = settings_api.playback_settings(document)
        options = {key: json.loads(value) for key, value in policy.engine_options(settings, Fraction(24), Fraction(120), 8).items()}
        self.assertEqual(options["smooth"]["algo"], 22)
        self.assertEqual(options["analyse"]["main"]["search"]["distance"], -16)
        self.assertEqual(options["smooth"]["mask"]["cover"], 17)

    def test_text_buffer_controls_are_normalized_and_numeric_choices_are_strict(self):
        document = settings_api.default_document()
        document["interpolation"]["buffered_frames"] = "8"
        self.assertEqual(settings_api.playback_settings(document)["buffered_frames"], 8)
        document["interpolation"]["fi_mode"] = 3.0
        with self.assertRaises(ValueError):
            settings_api.playback_settings(document)

    def test_unknown_fields_and_invalid_preferences_are_rejected(self):
        for section, key, value in (("preferences", "after_start", "daemon"), ("preferences", "new_files", "delete"), ("playback", "rate", "hardware_auto"), ("interpolation", "mv_wide", 4), ("interpolation", "typo", 1)):
            with self.subTest(section=section, key=key):
                document = settings_api.default_document()
                document[section][key] = value
                with self.assertRaises(ValueError):
                    settings_api.playback_settings(document)


if __name__ == "__main__":
    unittest.main()
