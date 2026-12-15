from collections.abc import Mapping
from fractions import Fraction
from typing import TYPE_CHECKING, TypedDict
from importlib import import_module
import sys
from types import ModuleType
import os
from pathlib import Path

import vapoursynth as vs


def load_policy() -> ModuleType:
    directory = Path(__file__).resolve().parent
    name = f"_open_svpflow_{hash(directory):x}"
    package = ModuleType(name)
    package.__path__ = [str(directory)]
    sys.modules.setdefault(name, package)
    module = import_module(".policy", name)
    if not module.__file__ or Path(module.__file__).resolve() != directory / "policy.py":
        raise ImportError("Unexpected player policy")
    return module


if TYPE_CHECKING:
    import policy
else:
    policy = load_policy()


class ResizeOptions(TypedDict, total=False):
    width: int
    height: int
    format: int
    dither_type: str
    matrix: int
    matrix_in_s: str
    range_s: str


def fixed_format(clip: vs.VideoNode) -> vs.VideoFormat:
    if clip.format is None:
        raise ValueError("Expected a fixed processing format")
    return clip.format


def load_plugins(core: vs.Core, directory: str | Path) -> None:
    for index, path in enumerate(policy.plugin_paths(directory), 1):
        identifier = "com.svp-team.flow" + str(index)
        loaded = [plugin for plugin in core.plugins() if plugin.identifier == identifier]
        if loaded:
            policy.need(len(loaded) == 1 and loaded[0].plugin_path and Path(loaded[0].plugin_path).resolve() == path.resolve(), "Another SVP implementation is already loaded")
        else:
            core.std.LoadPlugin(path=str(path))


def metadata_updates(props: Mapping[str, object]) -> dict[str, int]:
    properties: dict[str, int] = {}
    if "_Matrix" not in props and "_ColorSpace" in props:
        matrix = props["_ColorSpace"]
        if not isinstance(matrix, int):
            raise ValueError("Invalid color space")
        properties["_Matrix"] = matrix
    if hasattr(vs, "RANGE_FULL") and "_Range" not in props and "_ColorRange" in props:
        properties["_Range"] = int(vs.RANGE_FULL if props["_ColorRange"] == 0 else vs.RANGE_LIMITED)
    return properties


def prepare_metadata(clip: vs.VideoNode, source_rate: Fraction | None) -> vs.VideoNode:
    def bridge_metadata(n: int, f: vs.VideoFrame) -> vs.VideoFrame:
        properties = metadata_updates(f.props)
        if not properties:
            return f
        output = f.copy()
        output.props.update(properties)
        return output

    template = clip
    if source_rate is not None and (clip.fps_num, clip.fps_den) != (source_rate.numerator, source_rate.denominator):
        template = vs.core.std.AssumeFPS(clip, fpsnum=source_rate.numerator, fpsden=source_rate.denominator)
        if clip.fps_num > 0 and clip.fps_den > 0:
            clip = template
    return vs.core.std.ModifyFrame(template, clips=clip, selector=bridge_metadata)


def prepare_clip(clip: vs.VideoNode, output_bits: int | str = 8, dither: str = policy.DEFAULT_SETTINGS["dither"],
                 compatibility: str = "legacy", *, source_rate: Fraction | None = None) -> tuple[vs.VideoNode, vs.VideoNode]:
    core = vs.core
    policy.need(dither in policy.DITHER_TYPES, "Unsupported dither method")
    policy.need(compatibility in ("legacy", "svp"), "Unsupported conversion policy")
    policy.need(clip.width > 0 and clip.height > 0, "The input must have fixed dimensions; reinitialize the filter after a size change")
    clip = prepare_metadata(clip, source_rate)
    original = clip.format
    if original is not None:
        policy.need(original.color_family in (vs.YUV, vs.RGB, vs.GRAY), "Unsupported input color family")
    fixed_yuv = original is not None and original.color_family == vs.YUV
    yuv420 = original is not None and fixed_yuv and original.subsampling_w == original.subsampling_h == 1
    if output_bits == "source":
        bits = original.bits_per_sample if original is not None and original.sample_type == vs.INTEGER else 16
        output_bits = 8 if bits <= 8 else 10 if bits <= 10 else 16
    policy.need(output_bits in (8, 10, 16), "Output depth must be 8, 10, 16 or source")
    if output_bits == 8 and compatibility == "legacy":
        format_id = vs.YUV420P8 if yuv420 else vs.YUV444P8
    elif output_bits == 8:
        format_id = vs.YUV420P8
    elif output_bits == 10:
        format_id = vs.YUV420P10
    else:
        format_id = vs.YUV420P16
    format = core.get_video_format(format_id)
    unit_w, unit_h = 1 << format.subsampling_w, 1 << format.subsampling_h
    width, height = clip.width, clip.height
    native_width = (width + unit_w - 1) // unit_w * unit_w
    native_height = (height + unit_h - 1) // unit_h * unit_h
    padded = (native_width, native_height) != (width, height)

    conversions: dict[tuple[int | None, bool], vs.VideoNode] = {}

    def converted(matrix: int | None, input_rgb: bool) -> vs.VideoNode:
        key = matrix, input_rgb
        if key in conversions:
            return conversions[key]
        intermediate = core.query_video_format(vs.YUV, vs.INTEGER, format.bits_per_sample, 0, 0).id if padded else format_id
        options: ResizeOptions = {"width": width, "height": height, "format": intermediate, "dither_type": dither}
        if matrix is not None:
            options["matrix"] = matrix
            options["range_s"] = "limited"
        if input_rgb:
            options["matrix_in_s"] = "rgb"
        converter = core.resize.Spline36
        if compatibility == "svp":
            converter = core.resize.Point if yuv420 and not padded else core.resize.Bicubic
        source = core.std.SetFrameProps(clip, _Matrix=0) if input_rgb else clip
        result = converter(source, **options)
        if native_width != width:
            result = core.std.StackHorizontal([result, core.std.CropAbs(result, width=1, height=height, left=width - 1)])
        if native_height != height:
            result = core.std.StackVertical([result, core.std.CropAbs(result, width=native_width, height=1, top=height - 1)])
        if padded:
            converter = core.resize.Bicubic if compatibility == "svp" else core.resize.Spline36
            result = converter(result, format=format_id)
        conversions[key] = result
        return result

    if fixed_yuv:
        synthesis = converted(None, False)
    else:
        def select(n: int, f: vs.VideoFrame) -> vs.VideoNode:
            matrix = None
            if f.format.color_family in (vs.RGB, vs.GRAY):
                primaries = f.props.get("_Primaries", 1)
                matrix = primaries if isinstance(primaries, int) and primaries in (5, 6, 9) else 1
            return converted(matrix, f.format.color_family == vs.RGB)

        template = core.std.BlankClip(clip, width=native_width, height=native_height, format=format_id)
        synthesis = core.std.FrameEval(template, select, prop_src=clip)
    analysis_format = vs.YUV444P8 if format_id == vs.YUV444P8 else vs.YUV420P8
    analysis = core.resize.Point(synthesis, format=analysis_format, dither_type="none")
    return synthesis, analysis


def interpolate(clip: vs.VideoNode, settings: object, source: Fraction, target: Fraction,
                directory: str | Path, gpu: bool | None = None) -> vs.VideoNode:
    core = vs.core
    ratio = target / source
    max_source = ((2147483647 - 1) * ratio.denominator) // ratio.numerator + 1
    if clip.num_frames > max_source:
        clip = clip[:max_source]
    validated = policy.validate_settings(settings)
    bits, compatibility = validated["output_bits"], "legacy"
    if validated["schema"] == 2:
        source_bits = clip.format.bits_per_sample if clip.format is not None and clip.format.sample_type == vs.INTEGER else 16
        bits = policy.settings_api.synthesis_bits(validated, clip.width, clip.height, source_bits, target, gpu=gpu)
        compatibility = "legacy" if "legacy" in validated else "svp"
        core.num_threads = validated["processing_threads"] or os.cpu_count() or 1
    synthesis, analysis = prepare_clip(clip, bits, validated["dither"], compatibility=compatibility,
                                       source_rate=source)
    options = policy.engine_options(validated, source, target, fixed_format(synthesis).bits_per_sample, gpu=gpu)
    load_plugins(core, directory)
    super_result = core.svp1.Super(analysis, options["super"])
    vectors = core.svp1.Analyse(super_result["clip"], super_result["data"], analysis, options["analyse"])
    output = core.svp2.SmoothFps(synthesis, super_result["clip"], super_result["data"], vectors["clip"], vectors["data"], options["smooth"])
    desired = clip.width, clip.height
    if (output.width, output.height) != desired:
        full_chroma = core.query_video_format(vs.YUV, vs.INTEGER, fixed_format(output).bits_per_sample, 0, 0).id
        output = core.resize.Spline36(output, format=full_chroma)
        output = core.std.CropAbs(output, width=desired[0], height=desired[1])
    return output


def bootstrap(clip: vs.VideoNode, nominal_fps: object, refresh: object, payload: object) -> vs.VideoNode:
    value = policy.decode_payload(payload)
    attempt = policy.graph_attempt(value.get("attempt"))
    try:
        source = policy.source_rate(nominal_fps)
    except ValueError:
        policy.write_graph_report(attempt, {"message": "The video reports an invalid or unsupported frame rate."})
        raise
    try:
        target = policy.select_rate(source, refresh, value["fps"])
    except ValueError as error:
        policy.write_graph_report(attempt, {"message": str(error), "rate_error": True})
        raise
    try:
        output = interpolate(clip, value["settings"], source, target, value["plugins"])
    except (OSError, ValueError, RuntimeError, vs.Error):
        policy.write_graph_report(attempt, {"message": "The interpolation filter could not process this video."})
        raise
    if attempt is not None:
        def confirm_frame(n: int, f: vs.VideoFrame) -> vs.VideoFrame:
            policy.write_graph_report(attempt, {"target_fps": float(target)})
            return f
        first = output[:1]
        confirmed = vs.core.std.ModifyFrame(first, clips=first, selector=confirm_frame)
        output = confirmed if output.num_frames == 1 else confirmed + output[1:]
    return output


def register_output(namespace: Mapping[str, object]) -> None:
    if "video_in" not in namespace:
        return
    video = namespace["video_in"]
    if not isinstance(video, vs.VideoNode):
        raise ValueError("Invalid video_in")
    bootstrap(video, namespace["container_fps"], namespace["display_fps"], namespace["user_data"]).set_output()


player_globals: Mapping[str, object] = globals()
register_output(player_globals)
