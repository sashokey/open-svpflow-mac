from collections.abc import Callable, Sequence
from typing import ClassVar, override
from graph_api import VideoGraph, integer_property, load_graph, video_format
from fractions import Fraction
import json
import os
from pathlib import Path
import runpy
import tempfile
import unittest
from unittest.mock import patch

import vapoursynth as vs


ROOT = Path(__file__).resolve().parents[1]
RANGE_KEY = "_Range"
RANGE_LIMITED = vs.RANGE_LIMITED
RANGE_FULL = vs.RANGE_FULL


class GraphTests(unittest.TestCase):
    graph: ClassVar[VideoGraph]

    def test_graph_rejects_an_invalid_player_clip_before_loading_plugins(self) -> None:
        failure: Exception | None = None
        try:
            arguments: dict[str, object] = {"video_in": 42}
            runpy.run_path(str(ROOT / "player/graph.vpy"), init_globals=arguments)
        except (NameError, ValueError) as error:
            failure = error
        self.assertIsInstance(failure, ValueError)
        self.assertIn("video_in", str(failure))

    @classmethod
    @override
    def setUpClass(cls) -> None:
        cls.graph = load_graph(ROOT / "player" / "graph.vpy")
        vs.core.max_cache_size = 128

    def source(self, format: int, width: int = 320, height: int = 192, color: Sequence[float] | None = None,
               **props: int) -> vs.VideoNode:
        if "_ColorRange" in props:
            props[RANGE_KEY] = RANGE_LIMITED if props.pop("_ColorRange") == 1 else RANGE_FULL
        props.setdefault("_SARNum", 1)
        props.setdefault("_SARDen", 1)
        clip = vs.core.std.BlankClip(width=width, height=height, format=format, length=4, fpsnum=24, color=color)
        return vs.core.std.SetFrameProps(clip, **props) if props else clip

    def prepare(self, clip: vs.VideoNode, *, output_bits: int | str = 8, dither: str = "ordered",
                compatibility: str = "legacy") -> tuple[vs.VideoNode, vs.VideoNode]:
        return self.graph.prepare_clip(clip, output_bits, dither, compatibility)

    def plugins(self) -> Path:
        names = self.graph.policy.PLUGIN_NAMES
        locations = [Path(os.environ["OPEN_SVPFLOW_PLUGINS"])] if "OPEN_SVPFLOW_PLUGINS" in os.environ else [ROOT / "lib", ROOT / "target/release"]
        plugins = next((p for p in locations
                        if all((p / name).is_file() for name in names)), None)
        if plugins is None:
            self.skipTest("Requires built interpolation plugins")
        return plugins

    def native_output(self, source: vs.VideoNode, fps: int | Fraction, **overrides: object) -> vs.VideoNode:
        core = vs.core
        self.graph.load_plugins(core, self.plugins())
        settings = {"schema": 2, "backend": "cpu", "fi_mode": 5, "fi_shader": 11, "mv_grid": 16, **overrides}
        options = self.graph.policy.engine_options(settings, source.fps, Fraction(fps), 8)
        sup = core.svp1.Super(source, options["super"])
        vectors = core.svp1.Analyse(sup["clip"], sup["data"], source, options["analyse"])
        return core.svp2.SmoothFps(source, sup["clip"], sup["data"], vectors["clip"], vectors["data"],
                                    options["smooth"])

    def test_native_timing_treats_zero_pts_as_a_timestamp(self) -> None:
        def stamp(n: int, f: vs.VideoFrame) -> vs.VideoFrame:
            out = f.copy()
            out.props["_PTS"] = 40000 * n
            return out

        source = vs.core.std.BlankClip(width=192, height=128, format=vs.YUV420P8, length=3, fpsnum=25)
        stamped = vs.core.std.ModifyFrame(source, clips=source, selector=stamp)
        output = self.native_output(stamped, 50)
        points = [frame.props["_PTS"] for frame in output.frames()]
        expected = [0, 20000, 40000, 60000, 80000]
        self.assertEqual(points, expected)
        with self.native_output(source, 50).get_frame(1) as frame:
            self.assertNotIn("_PTS", frame.props)

    def test_copied_frame_does_not_inherit_the_next_sources_timestamp(self) -> None:
        def stamp(n: int, f: vs.VideoFrame) -> vs.VideoFrame:
            out = f.copy()
            if n:
                out.props["_PTS"] = 40000 * n
            return out

        source = vs.core.std.BlankClip(width=192, height=128, format=vs.YUV420P8, length=3, fpsnum=25)
        stamped = vs.core.std.ModifyFrame(source, clips=source, selector=stamp)
        output = self.native_output(stamped, 100)
        points = [frame.props.get("_PTS") for frame in output.frames()]
        expected = [None, None, None, None, 40000, 50000, 60000, 70000, 80000]
        self.assertEqual(points, expected)

    def test_native_duration_uses_exact_fractions_and_nominal_fallback(self) -> None:
        source = vs.core.std.BlankClip(width=192, height=128, format=vs.YUV420P8, length=3, fpsnum=25)
        stripped = vs.core.std.RemoveFrameProps(source, props=["_DurationNum", "_DurationDen"])
        for clip in (source, stripped):
            for fps in (50, 60, Fraction(60000, 1001)):
                with self.subTest(fps=fps, stripped=clip is stripped):
                    result = self.native_output(clip, fps)
                    for frame in result.frames():
                        duration = integer_property(frame, "_DurationNum"), integer_property(frame, "_DurationDen")
                        self.assertEqual(duration, (result.fps.denominator, result.fps.numerator))

    def test_mpv_duration_fits_signed_ints_without_flattening_variable_intervals(self) -> None:
        source = vs.core.std.BlankClip(width=192, height=128, format=vs.YUV420P8, length=4,
                                       fpsnum=24000, fpsden=1001)

        def stamp(n: int, f: vs.VideoFrame) -> vs.VideoFrame:
            frame = f.copy()
            frame.props["_DurationNum"] = (41708, 41709, 41708, 41708)[n]
            frame.props["_DurationDen"] = 1_000_000
            return frame

        variable = vs.core.std.ModifyFrame(source, clips=source, selector=stamp)
        movie = vs.core.std.SetFrameProps(variable, _MP_IMAGE=b"mpv")
        cases = [
            (Fraction(8000000, 33333), 10, Fraction(4170857281, 1001000000000)),
            (Fraction(4837283, 33592), 6, Fraction(2586624969209, 372470791000000)),
        ]
        for rate, boundary, expected in cases:
            with self.subTest(rate=rate):
                exact = self.native_output(variable, rate)
                playback = self.native_output(movie, rate)
                with exact.get_frame(boundary) as frame:
                    self.assertEqual(Fraction(integer_property(frame, "_DurationNum"), integer_property(frame, "_DurationDen")), expected)
                for index in (0, boundary, boundary + 1):
                    with playback.get_frame(index) as frame, exact.get_frame(index) as reference:
                        num = integer_property(frame, "_DurationNum")
                        den = integer_property(frame, "_DurationDen")
                        self.assertTrue(0 < num <= 2147483647, num)
                        self.assertTrue(0 < den <= 2147483647, den)
                        intended = Fraction(integer_property(reference, "_DurationNum"), integer_property(reference, "_DurationDen"))
                        self.assertLessEqual(abs(Fraction(num, den) - intended), Fraction(1, 2_000_000_000))

    def test_mpv_preserves_exact_representable_frame_intervals(self) -> None:
        source = vs.core.std.BlankClip(width=192, height=128, format=vs.YUV420P8, length=3, fpsnum=25)
        movie = vs.core.std.SetFrameProps(source, _MP_IMAGE=b"mpv")
        output = self.native_output(movie, Fraction(60000, 1001))
        for frame in output.frames():
            self.assertEqual((integer_property(frame, "_DurationNum"), integer_property(frame, "_DurationDen")), (1001, 60000))

    def test_native_variable_duration_straddles_two_source_frames(self) -> None:
        source = vs.core.std.BlankClip(width=192, height=128, format=vs.YUV420P8, length=3, fpsnum=25)
        def durations(n: int, f: vs.VideoFrame) -> vs.VideoFrame:
            out = f.copy()
            out.props["_DurationDen"] = 25 if n == 0 else 50
            return out
        variable = vs.core.std.ModifyFrame(source, clips=source, selector=durations)
        output = self.native_output(variable, 60)
        with output.get_frame(2) as frame:
            self.assertEqual((integer_property(frame, "_DurationNum"), integer_property(frame, "_DurationDen")), (7, 600))

    def test_playback_graph_preserves_variable_intervals_and_zero_pts(self) -> None:
        for nominal in (0, 25):
            with self.subTest(nominal=nominal):
                source = vs.core.std.BlankClip(width=192, height=128, format=vs.YUV420P8,
                                              length=3, fpsnum=nominal)

                def stamp(n: int, f: vs.VideoFrame) -> vs.VideoFrame:
                    out = f.copy()
                    out.props["_DurationNum"] = 1
                    out.props["_DurationDen"] = (25, 50, 25)[n]
                    out.props["_PTS"] = (0, 40000, 60000)[n]
                    return out

                variable = vs.core.std.ModifyFrame(source, clips=source, selector=stamp)
                result = self.graph.interpolate(variable, {"backend": "cpu"}, Fraction(25),
                                                   Fraction(60), self.plugins())
                self.assertEqual(result.fps, 60)
                observed = [(Fraction(integer_property(f, "_DurationNum"), integer_property(f, "_DurationDen")), f.props["_PTS"])
                            for f in result.frames()]
                expected = [(Fraction(1, 60), 0), (Fraction(1, 60), 16666),
                            (Fraction(7, 600), 33333), (Fraction(1, 120), 45000),
                            (Fraction(1, 100), 53333)]
                self.assertEqual(observed, expected)

    def test_mkv_millisecond_intervals_are_divided_exactly_at_triple_rate(self) -> None:
        source = vs.core.std.BlankClip(width=192, height=128, format=vs.YUV420P8,
                                       length=3, fpsnum=0)

        def stamp(n: int, f: vs.VideoFrame) -> vs.VideoFrame:
            out = f.copy()
            out.props["_DurationNum"] = (41000, 42000, 42000)[n]
            out.props["_DurationDen"] = 1_000_000
            return out

        clip = vs.core.std.ModifyFrame(source, clips=source, selector=stamp)
        rate = Fraction(24000, 1001)
        output = self.graph.interpolate(clip, {"backend": "cpu"}, rate, 3 * rate, self.plugins())
        durations = [Fraction(integer_property(f, "_DurationNum"), integer_property(f, "_DurationDen")) for f in output.frames()]
        self.assertEqual(durations[:6], [Fraction(41, 3000)] * 3 + [Fraction(14, 1000)] * 3)

    def test_playback_graph_falls_back_to_nominal_rate_without_durations(self) -> None:
        source = vs.core.std.BlankClip(width=192, height=128, format=vs.YUV420P8,
                                       length=3, fpsnum=0)
        rate = Fraction(24000, 1001)
        output = self.graph.interpolate(source, {"backend": "cpu"}, rate, 3 * rate, self.plugins())
        self.assertEqual(output.fps, 3 * rate)
        for frame in output.frames():
            self.assertEqual((integer_property(frame, "_DurationNum"), integer_property(frame, "_DurationDen")), (1001, 72000))
            self.assertNotIn("_PTS", frame.props)

    def test_both_motion_stages_reject_ambiguous_gpu_routing(self) -> None:
        core = vs.core
        self.graph.load_plugins(core, self.plugins())
        clip = self.source(vs.YUV420P8)
        sup = core.svp1.Super(clip, "{gpu:0}")
        vectors = core.svp1.Analyse(sup["clip"], sup["data"], clip, "{}")
        for routes, reason in (("gpuid:[0,0]", "duplicate gpuid"), ("gpu_stripe:0", "gpu_stripe")):
            with self.subTest(stage="analysis", routes=routes), self.assertRaisesRegex(vs.Error, reason):
                core.svp1.Analyse(sup["clip"], sup["data"], clip, "{" + routes + "}")
            with self.subTest(stage="synthesis", routes=routes), self.assertRaisesRegex(vs.Error, reason):
                core.svp2.SmoothFps(clip, sup["clip"], sup["data"], vectors["clip"], vectors["data"],
                                    "{rate:{num:3,den:1}," + routes + "}")

    def test_plugin_rejects_unrepresentable_frame_rate_before_rendering(self) -> None:
        core = vs.core
        self.graph.load_plugins(core, self.plugins())
        clip = self.source(vs.YUV420P8)
        sup = core.svp1.Super(clip, "{gpu:0}")
        vectors = core.svp1.Analyse(sup["clip"], sup["data"], clip, "{}")
        for rate in ("{num:9223372036854775807,den:1}", "{num:1,den:9223372036854775807,abs:true}"):
            with self.subTest(rate=rate), self.assertRaisesRegex(vs.Error, "64-bit"):
                core.svp2.SmoothFps(clip, sup["clip"], sup["data"], vectors["clip"], vectors["data"],
                                    "{gpuid:-1,scene:{mode:0},rate:" + rate + "}")

    def test_quality_map_does_not_depend_on_the_order_of_frame_requests(self) -> None:
        source = vs.core.std.Splice([vs.core.std.BlankClip(width=192, height=128, format=vs.YUV420P8,
                                    length=1, fpsnum=25, color=[value, 128, 128]) for value in range(128, 132)])
        for visible in (True, False):
            settings = {"native": {"smooth": {"debug": {"qmap": visible}}}, "scene_zero": 1}
            cold = self.native_output(source, 100, **settings)
            warm = self.native_output(source, 100, **settings)
            with cold.get_frame(1) as first, warm.get_frame(2), warm.get_frame(1) as second:
                for a, b in zip(first, second):
                    self.assertEqual(sum(x != y for x, y in zip(bytes(a), bytes(b))), 0)

    def test_auto_quarter_pixel_cpu_processes_ten_bit_sources(self) -> None:
        plugins = self.plugins()
        source = self.source(vs.YUV420P10)
        settings = {"schema": 2, "fi_precision": 4, "output_bits": "auto"}
        clip = self.graph.interpolate(source, settings, Fraction(24), Fraction(60), plugins, gpu=False)
        with clip.get_frame(1) as frame:
            self.assertEqual(frame.format.id, vs.YUV420P8)
            self.assertEqual(clip.fps, 60)

    def test_graph_confirms_target_only_after_producing_a_frame(self) -> None:
        policy = self.graph.policy
        plugins = self.plugins()
        payload = policy.encode_payload({"schema": 1, "plugins": str(plugins),
                                         "settings": {"backend": "cpu"}, "fps": "48", "attempt": 3})
        with tempfile.TemporaryDirectory() as directory, patch.dict(os.environ, OPEN_SVPFLOW_GRAPH_DIR=directory):
            report = Path(directory) / "graph-3.json"
            output = self.graph.bootstrap(self.source(vs.YUV420P8), 24, 60, payload)
            self.assertFalse(report.exists())
            with output.get_frame(0):
                response: object = json.loads(report.read_text())
                expected_report = {"target_fps": 48.0}
                self.assertEqual(response, expected_report)

    def test_reload_shares_the_policy_for_one_bundled_player(self) -> None:
        loaded = load_graph(ROOT / "player/graph.vpy")
        self.assertIs(loaded.policy, self.graph.policy)

    def test_only_first_playback_frame_requires_a_python_confirmation(self) -> None:
        from types import SimpleNamespace
        graph = self.graph.bootstrap
        policy = self.graph.policy
        payload = policy.encode_payload({"schema": 1, "plugins": "/unused", "settings": {},
                                         "fps": "60", "attempt": 2})
        for length in (1, 4):
            with self.subTest(length=length):
                calls: list[int] = []
                def observe(clip: vs.VideoNode, clips: vs.VideoNode, selector: Callable[[int, vs.VideoFrame], vs.VideoFrame]) -> vs.VideoNode:
                    def confirm(n: int, f: vs.VideoFrame) -> vs.VideoFrame:
                        calls.append(n)
                        return selector(n, f)
                    return vs.core.std.ModifyFrame(clip, clips=clips, selector=confirm)
                std = SimpleNamespace(ModifyFrame=observe)
                host = SimpleNamespace(core=SimpleNamespace(std=std))
                source = vs.core.std.BlankClip(width=32, height=32, format=vs.YUV420P8, length=length, fpsnum=60)
                reports: list[tuple[int, dict[str, float]]] = []

                def report(attempt: int, result: dict[str, float]) -> None:
                    reports.append((attempt, result))

                def interpolate(*args: object) -> vs.VideoNode:
                    return source

                with (patch.object(self.graph, "vs", host), patch.object(self.graph, "interpolate", interpolate),
                      patch.object(policy, "write_graph_report", report)):
                    output = graph(source, 24, 0, payload)
                    self.assertEqual((output.num_frames, output.fps), (length, Fraction(60)))
                    self.assertFalse(reports)
                    for index in range(length):
                        with output.get_frame(index) as frame:
                            self.assertEqual(frame.format.id, vs.YUV420P8)
                    expected_reports = [(2, {"target_fps": 60.0})]
                    self.assertEqual(reports, expected_reports)
                    expected_calls = [0]
                    self.assertEqual(calls, expected_calls)

    def test_source_size_is_preserved_without_a_fixed_processing_canvas(self) -> None:
        for width, height in ((320, 192), (1920, 1080), (3840, 2160)):
            with self.subTest(size=(width, height)):
                synthesis, analysis = self.prepare(self.source(vs.YUV420P8, width, height))
                self.assertEqual((synthesis.width, synthesis.height), (width, height))
                self.assertEqual((analysis.width, analysis.height), (width, height))

    def test_svp_compatibility_prepares_420_with_source_geometry_and_eight_bit_analysis(self) -> None:
        for format in (vs.YUV420P10, vs.YUV444P10, vs.RGB24):
            with self.subTest(format=format):
                clip = self.source(format, _Matrix=1, _Primaries=1, _Transfer=1)
                synthesis, analysis = self.prepare(clip, output_bits=10, dither="random", compatibility="svp")
                self.assertEqual((synthesis.width, synthesis.height, video_format(synthesis).id), (320, 192, vs.YUV420P10))
                self.assertEqual(video_format(analysis).id, vs.YUV420P8)
                with synthesis.get_frame(0) as frame:
                    self.assertEqual(frame.props["_Transfer"], 1)

    def test_svp_compatibility_pads_odd_input_without_resizing_content(self) -> None:
        synthesis, analysis = self.prepare(self.source(vs.RGB24, width=321, height=193), output_bits=8, compatibility="svp")
        self.assertEqual((synthesis.width, synthesis.height, video_format(synthesis).id), (322, 194, vs.YUV420P8))
        self.assertEqual((analysis.width, analysis.height), (322, 194))

    def test_widescreen_and_portrait_geometry_are_preserved(self) -> None:
        for size in ((640, 268), (192, 320)):
            with self.subTest(size=size):
                synthesis, _ = self.prepare(self.source(vs.YUV420P8, *size))
                self.assertEqual((synthesis.width, synthesis.height), size)
                with synthesis.get_frame(0) as frame:
                    sar = Fraction(integer_property(frame, "_SARNum"), integer_property(frame, "_SARDen"))
                    self.assertEqual(Fraction(frame.width, frame.height) * sar, Fraction(*size))

    def test_coprime_geometry_stays_original(self) -> None:
        synthesis, _ = self.prepare(self.source(vs.RGB24, width=321, height=193))
        self.assertEqual((synthesis.width, synthesis.height), (321, 193))

    def test_anamorphic_source_size_and_sample_aspect_are_preserved(self) -> None:
        clip = self.source(vs.YUV420P8, width=720, height=576, _SARNum=16, _SARDen=15)
        synthesis, _ = self.prepare(clip)
        self.assertEqual((synthesis.width, synthesis.height), (720, 576))
        with synthesis.get_frame(0) as frame:
            self.assertEqual(Fraction(frame.width, frame.height) * Fraction(integer_property(frame, "_SARNum"), integer_property(frame, "_SARDen")), Fraction(4, 3))

    def test_existing_10_bit_hdr_synthesis_and_metadata_are_preserved(self) -> None:
        clip = self.source(vs.YUV420P10, color=[400, 512, 512], _Matrix=9, _Transfer=16, _Primaries=9, _ColorRange=1)
        synthesis, analysis = self.prepare(clip, output_bits="source")
        self.assertEqual(video_format(synthesis).id, vs.YUV420P10)
        self.assertEqual(video_format(analysis).id, vs.YUV420P8)
        with synthesis.get_frame(0) as frame:
            self.assertEqual(frame[0][0, 0], 400)
            actual = tuple(frame.props[key] for key in ("_Matrix", "_Transfer", "_Primaries", RANGE_KEY))
            self.assertEqual(actual, (9, 16, 9, RANGE_LIMITED))

    def test_fixed_yuv_synthesis_does_not_evaluate_the_format_per_frame(self) -> None:
        clip = self.source(vs.YUV420P8, width=32, height=24, color=[100, 110, 150], _Matrix=1, _ColorRange=1)
        synthesis, _ = self.prepare(clip, dither="none", compatibility="svp")
        if not hasattr(synthesis, "node_name"):
            self.skipTest("Requires VapourSynth node inspection")
        self.assertNotEqual(synthesis.node_name, "FrameEval")
        for index in range(clip.num_frames):
            with synthesis.get_frame(index) as frame:
                actual = tuple(frame[p][0, 0] for p in range(3))
                self.assertEqual(actual, (100, 110, 150))

    def test_rgb_still_selects_a_matrix_from_each_frames_primaries(self) -> None:
        red = self.source(vs.RGB24, width=32, height=24, color=[255, 0, 0], _Matrix=0, _ColorRange=0)
        bt709 = vs.core.std.SetFrameProps(red, _Primaries=1)
        bt2020 = vs.core.std.SetFrameProps(red, _Primaries=9)
        synthesis, _ = self.prepare(bt709 + bt2020, dither="none", compatibility="svp")
        with synthesis.get_frame(0) as frame:
            self.assertEqual(frame.props["_Matrix"], 1)
        with synthesis.get_frame(bt709.num_frames) as frame:
            self.assertEqual(frame.props["_Matrix"], 9)

    def test_default_8_bit_and_explicit_synthesis_depths(self) -> None:
        clip = self.source(vs.YUV420P10, color=[400, 512, 512])
        for bits in (8, 10, 16):
            with self.subTest(bits=bits):
                synthesis, analysis = self.prepare(clip, output_bits=bits)
                self.assertEqual(video_format(synthesis).bits_per_sample, bits)
                self.assertEqual(video_format(analysis).bits_per_sample, 8)
                with synthesis.get_frame(0) as frame:
                    self.assertLessEqual(abs(frame[0][0, 0] - 400 * 2.0 ** (bits - 10)), 1)
        synthesis, _ = self.prepare(clip)
        self.assertEqual(video_format(synthesis).bits_per_sample, 8)

    def test_all_dither_modes_keep_quantization_within_one_8_bit_step(self) -> None:
        clip = self.source(vs.YUV420P10, color=[257, 512, 512], _Matrix=9, _Transfer=16, _Primaries=9, _ColorRange=1)
        for name in ("none", "ordered", "random", "error_diffusion"):
            with self.subTest(dither=name):
                synthesis, analysis = self.prepare(clip, output_bits=8, dither=name)
                self.assertEqual((synthesis.width, synthesis.height, video_format(synthesis).id), (320, 192, vs.YUV420P8))
                with synthesis.get_frame(0) as frame:
                    values = set(bytes(frame[0]))
                    expected = {64} if name == "none" else {64, 65}
                    self.assertEqual(values, expected)
                    actual = tuple(frame.props[key] for key in ("_Matrix", "_Transfer", "_Primaries", RANGE_KEY))
                    self.assertEqual(actual, (9, 16, 9, RANGE_LIMITED))
        with self.assertRaises(ValueError):
            self.prepare(clip, dither="invalid")

    def test_legacy_mpv_bridge_preserves_range_and_matrix(self) -> None:
        for legacy, expected in ((0, vs.RANGE_FULL), (1, vs.RANGE_LIMITED)):
            with self.subTest(legacy=legacy):
                props = {"_ColorRange": legacy, "_ColorSpace": 1}
                converted = self.graph.metadata_updates(props)
                self.assertEqual(converted["_Range"], expected)
                self.assertEqual(converted["_Matrix"], 1)

    def test_mpv_bridge_scales_each_range_to_16_bits(self) -> None:
        for color_range, expected in ((vs.RANGE_FULL, 25700), (vs.RANGE_LIMITED, 25600)):
            with self.subTest(color_range=color_range):
                clip = self.source(vs.YUV420P8, color=[100, 128, 128], _Range=color_range, _ColorSpace=1)
                synthesis, _ = self.prepare(clip, output_bits=16)
                with synthesis.get_frame(0) as frame:
                    self.assertEqual(frame[0][0, 0], expected)
                    self.assertEqual(frame.props["_Range"], color_range)
                    self.assertEqual(frame.props["_Matrix"], 1)

    def test_yuv_422_and_444_inputs_are_converted_without_8_bit_chroma_downsampling(self) -> None:
        for format in (vs.YUV422P8, vs.YUV444P8):
            with self.subTest(format=format):
                synthesis, analysis = self.prepare(self.source(format, color=[100, 128, 128]))
                self.assertEqual(video_format(synthesis).id, vs.YUV444P8)
                self.assertEqual(video_format(analysis).id, vs.YUV444P8)
                with synthesis.get_frame(0) as frame:
                    actual = tuple(frame[p][0, 0] for p in range(3))
                    self.assertEqual(actual, (100, 128, 128))

    def test_high_depth_inputs_keep_precision_in_native_16_bit_synthesis(self) -> None:
        for format, color, expected in ((vs.YUV420P12, [1600, 2048, 2048], 25600), (vs.YUV444P16, [25600, 32768, 32768], 25600)):
            with self.subTest(format=format):
                synthesis, analysis = self.prepare(self.source(format, color=color), output_bits="source")
                self.assertEqual(video_format(synthesis).id, vs.YUV420P16)
                self.assertEqual(video_format(analysis).id, vs.YUV420P8)
                with synthesis.get_frame(0) as frame:
                    self.assertEqual(frame[0][0, 0], expected)

    def test_rgb_red_converts_with_bt709_coefficients_and_limited_range(self) -> None:
        clip = self.source(vs.RGB24, color=[255, 0, 0], _Matrix=0, _Transfer=13, _Primaries=1, _ColorRange=0)
        synthesis, analysis = self.prepare(clip)
        self.assertEqual(video_format(synthesis).id, vs.YUV444P8)
        with synthesis.get_frame(0) as frame:
            for sample, expected in zip((frame[p][0, 0] for p in range(3)), (63, 102, 240)):
                self.assertLessEqual(abs(sample - expected), 1)
            actual = tuple(frame.props[key] for key in ("_Matrix", "_Transfer", "_Primaries", RANGE_KEY))
            self.assertEqual(actual, (1, 13, 1, RANGE_LIMITED))

    def test_rgb_hdr_uses_bt2020_matrix_and_keeps_pq_transfer(self) -> None:
        clip = self.source(vs.RGB48, color=[65535, 0, 0], _Matrix=0, _Transfer=16, _Primaries=9, _ColorRange=0)
        synthesis, _ = self.prepare(clip, output_bits="source")
        self.assertEqual(video_format(synthesis).id, vs.YUV420P16)
        with synthesis.get_frame(0) as frame:
            actual = tuple(frame.props[key] for key in ("_Matrix", "_Transfer", "_Primaries", RANGE_KEY))
            self.assertEqual(actual, (9, 16, 9, RANGE_LIMITED))

    def test_float_rgb_and_grayscale_are_supported(self) -> None:
        for format, color in ((vs.RGBS, [0.5, 0.5, 0.5]), (vs.GRAY8, [100]), (vs.GRAY16, [25600])):
            with self.subTest(format=format):
                synthesis, _ = self.prepare(self.source(format, color=color))
                with synthesis.get_frame(0) as frame:
                    self.assertEqual(frame.format.color_family, vs.YUV)
                    midpoint = 128 if frame.format.bits_per_sample == 8 else 32768
                    self.assertLessEqual(abs(frame[1][0, 0] - midpoint), 1)

    def test_odd_rgb_geometry_is_not_stretched_or_forced_to_even_dimensions(self) -> None:
        synthesis, _ = self.prepare(self.source(vs.RGB24, width=321, height=193, color=[0, 0, 0]))
        self.assertEqual((synthesis.width, synthesis.height, video_format(synthesis).id), (321, 193, vs.YUV444P8))
        with synthesis.get_frame(0) as frame:
            self.assertEqual((integer_property(frame, "_SARNum"), integer_property(frame, "_SARDen")), (1, 1))


if __name__ == "__main__":
    unittest.main()
