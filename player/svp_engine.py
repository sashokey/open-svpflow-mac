from __future__ import annotations

from collections.abc import Iterable, Mapping
import copy
from fractions import Fraction
import json
import math
from typing import TYPE_CHECKING, Literal, SupportsFloat, SupportsIndex, TypedDict, TypeVar, Union

if TYPE_CHECKING:
    from typing import TypeGuard


Record = dict[str, object]
NativeOptions = dict[str, Record]
T = TypeVar("T")
FrameCount = Union[int, Literal["auto"]]


class ArtifactsMasking(TypedDict):
    cover: int
    area: int


class MotionGrid(TypedDict):
    block: int
    overlap: int


class SearchRadius(TypedDict):
    fine: int
    coarse: int


class LegacySettings(TypedDict):
    schema: Literal[1]
    rate_mode: str
    interpolation_mode: int
    shader: int
    artifacts_masking: ArtifactsMasking
    motion_precision: int
    motion_grid: MotionGrid
    decrease_grid_step: int
    search_radius: SearchRadius
    wide_search: bool
    coarse_width: int
    scene_changes: str
    duplicate_frames_removal: bool
    output_bits: int | Literal["source"]
    dither: str
    backend: str
    gpu_device: int
    buffered_frames: FrameCount
    concurrent_frames: FrameCount
    native: NativeOptions


DEFAULT_SETTINGS: LegacySettings = {
    "schema": 1,
    "rate_mode": "monitor_auto",
    "interpolation_mode": 3,
    "shader": 23,
    "artifacts_masking": {"cover": 80, "area": 0},
    "motion_precision": 2,
    "motion_grid": {"block": 16, "overlap": 2},
    "decrease_grid_step": 0,
    "search_radius": {"fine": 0, "coarse": -8},
    "wide_search": True,
    "coarse_width": 1050,
    "scene_changes": "nearest",
    "duplicate_frames_removal": False,
    "output_bits": 8,
    "dither": "ordered",
    "backend": "gpu",
    "gpu_device": 0,
    "buffered_frames": "auto",
    "concurrent_frames": "auto",
    "native": {"super": {}, "analyse": {}, "smooth": {}},
}
DITHER_TYPES = ("none", "ordered", "random", "error_diffusion")
NATIVE_INT_MAX = 2147483647
TARGET_RATE_LIMIT = "The target frame rate exceeds native timing limits."
NATIVE_ALGORITHMS = (1, 2, 11, 13, 21, 22, 23)
NATIVE_BLOCKS = ((4, 4), (8, 4), (8, 8), (16, 8), (16, 16), (32, 16), (32, 32))
NATIVE_RESERVED = {"super": ("gpu",), "analyse": ("gpu", "gpuid"), "smooth": ("rate", "api", "gpuid", "render")}


def need(value: object, message: str) -> None:
    if not value:
        raise ValueError(message)


def bounded_int(value: object, low: int, high: int, name: str) -> int:
    if type(value) is not int or not low <= value <= high:
        raise ValueError("Invalid " + name)
    return value


def choice(value: object, choices: Iterable[T], label: str) -> T:
    for item in choices:
        if type(value) is type(item) and value == item:
            return item
    raise ValueError("Unsupported " + label)


def scaled_metric(value: object, multiplier: int, name: str) -> None:
    bounded_int(value, -(NATIVE_INT_MAX + 1) // multiplier, NATIVE_INT_MAX // multiplier, "scaled native " + name)


def is_record(value: object) -> TypeGuard[Record]:
    if type(value) is not dict:
        return False
    mapping: Mapping[object, object] = value
    return all(type(key) is str for key in mapping)


def record(value: object, message: str) -> Record:
    if not is_record(value):
        raise ValueError(message)
    return value


def section(value: Mapping[str, object], name: str, *path: str) -> Record:
    result = record(value.get(name), "Native " + name + " must be an object")
    for key in path:
        result = record(result.get(key), "Native " + key + " must be an object")
    return result


def closed(value: object, keys: Iterable[str], name: str) -> Record:
    message = "Invalid " + name + " fields"
    fields = record(value, message)
    need(set(fields) == set(keys), message)
    return fields


def merged(base: Mapping[str, object], change: Mapping[str, object]) -> Record:
    result = copy.deepcopy(dict(base))
    for key, value in change.items():
        previous = result.get(key)
        result[key] = merged(previous, value) if is_record(value) and is_record(previous) else copy.deepcopy(value)
    return result


def merged_options(base: NativeOptions, change: NativeOptions) -> NativeOptions:
    return {key: merged(options, change[key]) for key, options in base.items()}


def valid_gpu_stripe(value: object) -> bool:
    if value is None:
        return True
    if type(value) is float and value.is_integer():
        value = int(value)
    return type(value) is int and 1 <= value <= 0xFFFF_FFFF


def _native_sections(value: object) -> NativeOptions:
    native = closed(value, NATIVE_RESERVED, "native options")
    sections = {}
    for key, reserved in NATIVE_RESERVED.items():
        options = record(native[key], "Native " + key + " options must be an object")
        need(not set(options).intersection(reserved), "Native " + key + " timing/backend keys are reserved: " + ", ".join(reserved))
        if key in ("analyse", "smooth"):
            need(valid_gpu_stripe(options.get("gpu_stripe")), "Invalid " + key + " gpu_stripe")
        sections[key] = options
    smooth = sections["smooth"]
    if "mask" in smooth:
        section(smooth, "mask")
    if "scene" in smooth:
        scene = section(smooth, "scene")
        if "limits" in scene:
            section(scene, "limits")
    return sections


def frame_count(value: object, maximum: int, key: str) -> FrameCount:
    if value == "auto":
        return "auto"
    return bounded_int(value, 1, maximum, key)


def _legacy_fields(value: Record) -> LegacySettings:
    need(type(value["schema"]) is int and value["schema"] == 1 and value["rate_mode"] == "monitor_auto", "Unsupported settings schema")
    wide, dedup = value["wide_search"], value["duplicate_frames_removal"]
    if type(wide) is not bool or type(dedup) is not bool:
        raise ValueError("Boolean settings must use JSON booleans")
    masking = closed(value["artifacts_masking"], ("cover", "area"), "artifacts masking")
    grid = closed(value["motion_grid"], ("block", "overlap"), "motion grid")
    radius = closed(value["search_radius"], ("fine", "coarse"), "search radius")
    limit = NATIVE_INT_MAX // 256
    return {
        "schema": 1,
        "rate_mode": "monitor_auto",
        "interpolation_mode": bounded_int(value["interpolation_mode"], 0, 3, "interpolation mode"),
        "shader": choice(value["shader"], NATIVE_ALGORITHMS, "shader"),
        "artifacts_masking": {
            "cover": bounded_int(masking["cover"], 0, NATIVE_INT_MAX, "mask cover"),
            "area": bounded_int(masking["area"], 0, NATIVE_INT_MAX, "mask area"),
        },
        "motion_precision": choice(value["motion_precision"], (1, 2, 4), "motion precision"),
        "motion_grid": {
            "block": choice(grid["block"], (4, 8, 16, 32), "motion block"),
            "overlap": bounded_int(grid["overlap"], 0, 3, "motion overlap"),
        },
        "decrease_grid_step": bounded_int(value["decrease_grid_step"], 0, 3, "grid refinement"),
        "search_radius": {
            "fine": bounded_int(radius["fine"], -limit, limit, "search radius"),
            "coarse": bounded_int(radius["coarse"], -limit, limit, "search radius"),
        },
        "wide_search": wide,
        "coarse_width": bounded_int(value["coarse_width"], 0, NATIVE_INT_MAX, "coarse width"),
        "scene_changes": choice(value["scene_changes"], ("nearest", "blend"), "scene-change handling"),
        "duplicate_frames_removal": dedup,
        "output_bits": "source" if value["output_bits"] == "source" else choice(value["output_bits"], (8, 10, 16), "output depth"),
        "dither": choice(value["dither"], DITHER_TYPES, "dither method"),
        "backend": choice(value["backend"], ("gpu", "cpu"), "synthesis backend"),
        "gpu_device": bounded_int(value["gpu_device"], 0, NATIVE_INT_MAX, "GPU device"),
        "buffered_frames": frame_count(value["buffered_frames"], 9999, "buffered_frames"),
        "concurrent_frames": frame_count(value["concurrent_frames"], 99, "concurrent_frames"),
        "native": _native_sections(value["native"]),
    }


def legacy_settings(value: object) -> LegacySettings:
    supplied = record(value, "Invalid settings fields")
    need(set(supplied) <= set(DEFAULT_SETTINGS), "Invalid settings fields")
    settings = _legacy_fields(merged(DEFAULT_SETTINGS, supplied))
    try:
        encoded = json.dumps(settings, separators=(",", ":"), allow_nan=False).encode("utf-8")
    except (TypeError, ValueError, RecursionError) as error:
        raise ValueError("Settings must contain finite JSON values") from error
    need(len(encoded) <= 65536, "Settings must contain at most 65536 bytes")
    return settings


def source_rate(value: object) -> Fraction:
    need(type(value) in (int, float, str, Fraction) and type(value) is not bool, "Invalid source frame rate")
    if type(value) is float:
        need(math.isfinite(value), "Invalid source frame rate")
    try:
        rate = Fraction(str(value))
    except (ValueError, ZeroDivisionError) as error:
        raise ValueError("Invalid source frame rate") from error
    need(rate > 0, "Source frame rate must be positive")
    for nominal in (Fraction(24000, 1001), Fraction(30000, 1001), Fraction(60000, 1001)):
        if abs(rate - nominal) < Fraction(1, 10000):
            return nominal
    result = rate.limit_denominator(1001000)
    need(result > 0, "Source frame rate is too small to represent")
    need(result.numerator <= NATIVE_INT_MAX and result.denominator <= NATIVE_INT_MAX, "Source frame rate exceeds native timing fields")
    return result


def target_rate(value: object) -> Fraction:
    invalid = "Enter a positive target frame rate as a number or fraction."
    try:
        rate = Fraction(str(value))
    except (ValueError, ZeroDivisionError) as error:
        raise ValueError(invalid) from error
    need(rate > 0, invalid)
    need(rate.numerator <= NATIVE_INT_MAX and rate.denominator <= NATIVE_INT_MAX, TARGET_RATE_LIMIT)
    return rate


def native_timing(source: Fraction, target: Fraction) -> bool:
    ratio = target / source
    return 1 < ratio <= NATIVE_INT_MAX // 256 and ratio.denominator <= NATIVE_INT_MAX


def select_rate(source: object, display: object, explicit: object = "auto") -> Fraction:
    source = source_rate(source)
    if type(explicit) is str and explicit.startswith("source*"):
        target = target_rate(source * target_rate(explicit[7:]))
    elif explicit not in (None, "auto", "monitor/2", "monitor/3"):
        target = target_rate(explicit)
    else:
        try:
            hz = float(display) if isinstance(display, (str, bytes, bytearray, SupportsFloat, SupportsIndex)) else 0.0
        except (TypeError, ValueError, OverflowError):
            hz = 0
        need(math.isfinite(hz) and hz > 0, "Display refresh rate is unavailable.")
        if explicit in ("monitor/2", "monitor/3"):
            hz /= 2 if explicit == "monitor/2" else 3
        need(hz > source, "The target frame rate must be higher than the video's frame rate.")
        need(hz <= NATIVE_INT_MAX, TARGET_RATE_LIMIT)
        denominator_limit = min(1001000, NATIVE_INT_MAX // source.numerator, NATIVE_INT_MAX // math.ceil(hz))
        target = Fraction(str(hz)).limit_denominator(denominator_limit)
    need(target > source, "The target frame rate must be higher than the video's frame rate.")
    need(native_timing(source, target), TARGET_RATE_LIMIT)
    return target


def refinements(value: object) -> list[Record]:
    message = "Native refinement must be an array of objects"
    if type(value) is not list:
        raise ValueError(message)
    stages: list[object] = value
    return [record(stage, message) for stage in stages]


def _validate_search(analyse: Record, stages: list[Record], multiplier: int) -> None:
    main = record(analyse.get("main", {}), "Native main search must be an object")
    search = record(main.get("search", {}), "Native main search must be an object")
    coarse = record(search.get("coarse", {}), "Native search options must be objects")
    searches = [search, coarse] + [record(stage.get("search", {}), "Native search options must be objects") for stage in stages]
    for fields in searches:
        if "distance" in fields:
            bounded_int(fields["distance"], -(NATIVE_INT_MAX // 256), NATIVE_INT_MAX // 256, "native search radius")
    if "width" in coarse:
        bounded_int(coarse["width"], -NATIVE_INT_MAX, NATIVE_INT_MAX, "native coarse width")
    penalty = record(main.get("penalty", {}), "Native penalty and coarse bad options must be objects")
    bad = record(coarse.get("bad", {}), "Native penalty and coarse bad options must be objects")
    scaled_metric(penalty.get("lsad", 8000), multiplier, "penalty lsad")
    scaled_metric(bad.get("sad", 1000), multiplier, "coarse bad sad")


def _validate_analysis(analyse: Record, gpu: bool) -> None:
    block = record(analyse["block"], "Native motion block must be an object")
    width, height = block["w"], block["h"]
    if type(width) is not int or type(height) is not int or (width, height) not in NATIVE_BLOCKS:
        raise ValueError("Unsupported native motion block dimensions")
    divisor = (0, 8, 4, 2)[bounded_int(block["overlap"], 0, 3, "native motion overlap")]
    overlap = [0, 0] if divisor == 0 or width == 4 else [width // divisor, height // divisor]
    stages = refinements(analyse["refine"])
    need(width != 4 or not stages, "Native refinement is unavailable for 4-pixel blocks")
    block_multiplier = width * height * 2
    multiplier = block_multiplier
    for stage in stages:
        need(1 not in overlap, "Native refinement cannot halve a one-pixel overlap")
        need(width >= 8 and height >= 8, "Native refinement requires blocks of at least 8x8 before division")
        width, height = width // 2, height // 2
        overlap = [item // 2 for item in overlap]
        multiplier //= 4
        scaled_metric(stage.get("thsad", 200), multiplier, "refinement thsad")
    _validate_search(analyse, stages, block_multiplier)
    need(gpu or all(item % 2 == 0 for item in overlap), "CPU synthesis requires an even pixel overlap")
    bounded_int(analyse.get("vectors", 3), 1, 3, "native vector directions")
    special = record(analyse.get("special", {}), "Native synthesis requires adjacent-frame vectors (delta 1)")
    need(special.get("delta", 1) == 1, "Native synthesis requires adjacent-frame vectors (delta 1)")


def validate_engine_options(options: NativeOptions, bits: int, gpu: bool, ratio: Fraction) -> None:
    sup, analyse, smooth = (options[key] for key in ("super", "analyse", "smooth"))
    pel = choice(sup["pel"], (1, 2, 4), "native motion precision")
    need(type(sup["full"]) is bool and type(sup.get("lean", False)) is bool, "Native full/lean options must be booleans")
    need(sup["full"] or pel == 1, "Native reduced super clips require pixel precision")
    scale = record(sup["scale"], "Native super scale must be an object")
    need(not sup.get("lean", False) or gpu and pel <= 2 and sup["full"] and scale.get("down", 4) == 4, "Native lean super requires GPU, precision 1/2, full data and default downscaling")
    _validate_analysis(analyse, gpu)
    choice(smooth["algo"], NATIVE_ALGORITHMS, "native shader")
    scene = record(smooth["scene"], "Native scene options must be an object")
    mode = bounded_int(scene["mode"], 0, 3, "native interpolation mode")
    need(mode != 2 or ratio >= 2, "Interpolation mode 2 requires at least twice the source frame rate")
    dedup = smooth["dedup"]
    if type(dedup) is not int and type(dedup) is not float and type(dedup) is not bool:
        raise ValueError("Native dedup must be numeric")
    need(dedup <= 0 or bits == 8, "Duplicate-frame removal requires 8-bit synthesis")
    need(type(smooth["block"]) is bool, "Native block mode must be boolean")
    need(not gpu or not smooth["block"], "Native block mode is unavailable with GPU synthesis")
    cubic = bounded_int(smooth.get("cubic", 0), -NATIVE_INT_MAX, NATIVE_INT_MAX, "native cubic mode")
    need(gpu or cubic <= 0, "Native cubic mode is unavailable with CPU synthesis")
    debug = record(smooth["debug"], "Native debug options must be an object")
    flags = bounded_int(debug["flags"], -9223372036854775808, 9223372036854775807, "native debug flags")
    if not gpu and bits > 8:
        need(pel <= 2, "High-depth CPU synthesis requires precision 1 or 2")
        need(flags & 7 == 0, "High-depth CPU synthesis requires a native reference shader and compatible debug flags")


def legacy_options(settings: object, source: object, target: object, bits: int, gpu: bool | None = None) -> NativeOptions:
    value = legacy_settings(settings)
    source = source_rate(source)
    target = target_rate(target)
    need(native_timing(source, target), "Interpolation rates exceed native phase timing")
    need(bits in (8, 10, 16), "Only 8-bit, 10-bit and 16-bit synthesis is supported")
    need(gpu is None or type(gpu) is bool, "GPU override must be boolean")
    gpu = value["backend"] == "gpu" if gpu is None else gpu
    ratio = target / source
    grid, radius = value["motion_grid"], value["search_radius"]
    relative = ratio.denominator == 1 and source.numerator * ratio.numerator <= 9223372036854775807 and source.numerator * ratio.numerator * source.denominator <= 18446744073709551615
    rate = {"num": ratio.numerator, "den": 1, "abs": False} if relative else {"num": target.numerator, "den": target.denominator, "abs": True}
    device = value["gpu_device"] if gpu else -1
    options: NativeOptions = {
        "super": {"pel": value["motion_precision"], "gpu": 1 if gpu else 0, "full": True, "scale": {"up": 0}, "rc": True},
        "analyse": {
            "block": {"w": grid["block"], "h": grid["block"], "overlap": grid["overlap"]},
            "gpuid": device,
            "exact": not gpu,
            "main": {"search": {"type": 4, "distance": radius["fine"], "coarse": {"type": 4, "distance": radius["coarse"], "width": value["coarse_width"], "satd": True, "bad": {"sad": 1000, "range": -24 if value["wide_search"] else 0}}}},
            "refine": [{"thsad": 200} for _ in range(value["decrease_grid_step"])],
        },
        "smooth": {
            "rate": rate, "algo": value["shader"], "api": 0, "gpuid": device, "gpu_qn": 2,
            "scene": {"mode": value["interpolation_mode"], "blend": value["scene_changes"] == "blend", "adaptive": 210, "force13": True, "luma": 1.5, "limits": {"blocks": 20, "blocks13": 0, "ignore": 4, "zero": 200, "m1": 1600, "m2": 2800, "scene": 4000}},
            "mask": {"cover": value["artifacts_masking"]["cover"], "area": value["artifacts_masking"]["area"], "still": False, "peel": False},
            "dedup": int(value["duplicate_frames_removal"]), "block": False,
            "debug": {"flags": 0, "vectors": False, "qmap": False, "qmode": False, "zerox": False, "zeroy": False, "tt": False},
        },
    }
    options = merged_options(options, value["native"])
    validate_engine_options(options, bits, gpu, ratio)
    return options
