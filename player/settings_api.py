from __future__ import annotations

from collections.abc import Iterable, Mapping
import copy
from fractions import Fraction
import json
import math
import os
from pathlib import Path
import stat
import tempfile
from typing import TYPE_CHECKING, Literal, TypedDict, Union

if not TYPE_CHECKING and __package__:
    from . import svp_engine as engine
else:
    import svp_engine as engine


class Controls(TypedDict):
    fi_mode: int
    fi_shader: int
    fi_masking: int
    fi_precision: int
    mv_grid: int
    mv_refine: int | Literal["legacy"]
    mv_radius: int | Literal["legacy"]
    mv_wide: int
    mv_coarsewidth: int
    fi_scene_changes: int
    fi_duplicates: int
    output_bits: int | Literal["auto", "source"]
    limit_10bit: int
    dither: str
    backend: str
    gpu_device: int
    gpu_queues: int
    processing_threads: int
    buffered_frames: engine.FrameCount
    concurrent_frames: engine.FrameCount
    scene_adaptive: int
    scene_blocks: int
    scene_blocks13: int
    scene_ignore: int
    scene_zero: int
    scene_m1: int
    scene_m2: int
    scene_threshold: int
    scene_luma: float
    mask_area_sharp: float
    mask_area_blend: float
    search_lambda: float
    search_plevel: float
    native: engine.NativeOptions


class Preservation(TypedDict):
    settings: engine.LegacySettings
    controls: Controls


class _Preserved(TypedDict, total=False):
    legacy: Preservation


class Interpolation(Controls, _Preserved):
    schema: Literal[2]


class Playback(TypedDict):
    rate: str
    fps: str


class Preferences(TypedDict):
    new_files: str
    after_start: str


class Document(_Preserved):
    schema: Literal[2]
    interpolation: Controls
    playback: Playback
    preferences: Preferences


Settings = Union[Interpolation, engine.LegacySettings]


MAX_DOCUMENT_SIZE = 131072
INTERPOLATION_DEFAULTS: Controls = {
    "fi_mode": 4, "fi_shader": 23, "fi_masking": 0, "fi_precision": 2,
    "mv_grid": 12, "mv_refine": 0, "mv_radius": 2, "mv_wide": 1,
    "mv_coarsewidth": 1050, "fi_scene_changes": 1, "fi_duplicates": 0,
    "output_bits": "auto", "limit_10bit": 72, "dither": "random",
    "backend": "gpu", "gpu_device": 0, "gpu_queues": 2,
    "processing_threads": 0, "buffered_frames": "auto", "concurrent_frames": "auto",
    "scene_adaptive": 210, "scene_blocks": 20, "scene_blocks13": 0,
    "scene_ignore": 4, "scene_zero": 200, "scene_m1": 1600,
    "scene_m2": 2800, "scene_threshold": 4000, "scene_luma": 1.5,
    "mask_area_sharp": 1.0, "mask_area_blend": 0.4,
    "search_lambda": 10.0, "search_plevel": 1.5,
    "native": {"super": {}, "analyse": {}, "smooth": {}},
}
GRID = {32: (32, 0), 28: (32, 1), 24: (32, 2), 16: (16, 0), 14: (16, 1), 12: (16, 2), 8: (8, 0), 7: (8, 1), 6: (8, 2)}
PLAYBACK_DEFAULTS: Playback = {"rate": "monitor", "fps": "120"}
PREFERENCE_DEFAULTS: Preferences = {"new_files": "append", "after_start": "quit_app"}
RATES = {"monitor": "auto", "monitor_half": "monitor/2", "monitor_third": "monitor/3", "source_2": "source*2", "source_2_5": "source*5/2", "source_3": "source*3", "source_4": "source*4", "source_5": "source*5"}
LIMITATIONS = [
    "The fixed film preset is an application preset, not a recovered universal SVP Manager factory or Automatic profile. Parameter mappings follow the documented SVPflow API and inspected generator behavior.",
    "Automatic duplicate-cadence removal from SVP Manager is not reproduced. It is unavailable in the new preset; legacy native dedup settings remain preserved and are not represented as equivalent.",
    "The automatic 10-bit limit uses a 4K-equivalent pixel-rate budget. This is an explicit compatibility policy; the closed manager's exact selection formula has not been verified.",
    "Analysis remains 8-bit. New presets prepare YUV 4:2:0; odd dimensions use edge padding which is cropped after synthesis. Legacy presets retain their conversion behavior.",
    "The installed components choose the thread count and default GPU queues automatically. Local playback preserves HDR metadata.",
]


def default_document() -> Document:
    return {"schema": 2, "interpolation": copy.deepcopy(INTERPOLATION_DEFAULTS), "playback": copy.deepcopy(PLAYBACK_DEFAULTS), "preferences": copy.deepcopy(PREFERENCE_DEFAULTS)}


def _numeric_text(value: object) -> object:
    if type(value) is str and value.isascii() and value.isdigit():
        return int(value)
    return value


def _depth(value: object) -> int | Literal["auto", "source"]:
    if value == "auto":
        return "auto"
    if value == "source":
        return "source"
    return engine.choice(value, (8, 10, 16), "output_bits")


def _controls(value: engine.Record) -> Controls:
    fields = engine.merged(INTERPOLATION_DEFAULTS, {key: item for key, item in value.items() if key in INTERPOLATION_DEFAULTS})

    def integer(key: str) -> int:
        return engine.bounded_int(fields[key], 0, engine.NATIVE_INT_MAX, key)

    def number(key: str, maximum: int) -> float:
        item = fields[key]
        if (type(item) is not int and type(item) is not float) or not 0 <= item <= maximum or not math.isfinite(item):
            raise ValueError("Invalid " + key)
        return item

    refine = _numeric_text(fields["mv_refine"])
    radius = fields["mv_radius"]
    return {
        "fi_mode": engine.choice(fields["fi_mode"], (1, 2, 3, 4, 5), "fi_mode"),
        "fi_shader": engine.choice(fields["fi_shader"], (*engine.NATIVE_ALGORITHMS, 10), "fi_shader"),
        "fi_masking": integer("fi_masking"),
        "fi_precision": engine.choice(fields["fi_precision"], (0, 1, 2, 4), "fi_precision"),
        "mv_grid": engine.choice(fields["mv_grid"], GRID, "mv_grid"),
        "mv_refine": "legacy" if refine == "legacy" else engine.bounded_int(refine, 0, engine.NATIVE_INT_MAX, "mv_refine"),
        "mv_radius": "legacy" if radius == "legacy" else engine.choice(radius, (0, 1, 2, 3), "mv_radius"),
        "mv_wide": engine.choice(fields["mv_wide"], (0, 1, 2, 3), "mv_wide"),
        "mv_coarsewidth": integer("mv_coarsewidth"),
        "fi_scene_changes": engine.choice(fields["fi_scene_changes"], (0, 1), "fi_scene_changes"),
        "fi_duplicates": engine.choice(fields["fi_duplicates"], (0,), "fi_duplicates"),
        "output_bits": _depth(fields["output_bits"]),
        "limit_10bit": integer("limit_10bit"),
        "dither": engine.choice(fields["dither"], engine.DITHER_TYPES, "dither"),
        "backend": engine.choice(fields["backend"], ("gpu", "cpu"), "backend"),
        "gpu_device": integer("gpu_device"),
        "gpu_queues": engine.bounded_int(fields["gpu_queues"], 1, 8, "GPU queues"),
        "processing_threads": engine.bounded_int(fields["processing_threads"], 0, 99, "processing threads"),
        "buffered_frames": engine.frame_count(_numeric_text(fields["buffered_frames"]), 9999, "buffered_frames"),
        "concurrent_frames": engine.frame_count(_numeric_text(fields["concurrent_frames"]), 99, "concurrent_frames"),
        "scene_adaptive": integer("scene_adaptive"),
        "scene_blocks": integer("scene_blocks"),
        "scene_blocks13": integer("scene_blocks13"),
        "scene_ignore": integer("scene_ignore"),
        "scene_zero": integer("scene_zero"),
        "scene_m1": integer("scene_m1"),
        "scene_m2": integer("scene_m2"),
        "scene_threshold": integer("scene_threshold"),
        "scene_luma": number("scene_luma", 5),
        "mask_area_sharp": number("mask_area_sharp", 100),
        "mask_area_blend": number("mask_area_blend", 1),
        "search_lambda": number("search_lambda", 1000),
        "search_plevel": number("search_plevel", 100),
        "native": engine.legacy_settings({"native": fields["native"]})["native"],
    }


def _interpolation_fields(value: object) -> engine.Record:
    fields = engine.record(value, "Interpolation settings must be an object")
    engine.need("schema" not in fields or type(fields["schema"]) is int and fields["schema"] == 2, "Unsupported interpolation schema")
    engine.need(set(fields) <= set(INTERPOLATION_DEFAULTS) | {"schema", "legacy"}, "Unknown interpolation settings")
    return fields


def validate_interpolation(value: object) -> Interpolation:
    fields = _interpolation_fields(value)
    controls = _controls(fields)
    preserved: _Preserved = {}
    if "legacy" in fields:
        legacy = engine.closed(fields["legacy"], ("settings", "controls"), "legacy settings")
        preserved["legacy"] = {"settings": engine.legacy_settings(legacy["settings"]), "controls": validate_interpolation(legacy["controls"])}
    return {**controls, **preserved, "schema": 2}


def _document_controls(value: object, message: str) -> Controls:
    fields = _interpolation_fields(value)
    engine.need("legacy" not in fields, message)
    return _controls(fields)


def _migrate(value: object) -> Document:
    legacy = engine.legacy_settings(value)
    document = default_document()
    controls = document["interpolation"]
    controls["fi_mode"] = {0: 5, 1: 3, 2: 1, 3: 4}[legacy["interpolation_mode"]]
    controls["fi_shader"] = legacy["shader"]
    controls["fi_masking"] = legacy["artifacts_masking"]["area"]
    controls["fi_precision"] = legacy["motion_precision"]
    controls["mv_wide"] = 1 if legacy["wide_search"] else 0
    controls["mv_coarsewidth"] = legacy["coarse_width"]
    controls["fi_scene_changes"] = 0 if legacy["scene_changes"] == "blend" else 1
    controls["output_bits"] = legacy["output_bits"]
    controls["dither"] = legacy["dither"]
    controls["backend"] = legacy["backend"]
    controls["gpu_device"] = legacy["gpu_device"]
    controls["buffered_frames"] = legacy["buffered_frames"]
    controls["concurrent_frames"] = legacy["concurrent_frames"]
    for step, (block, overlap) in GRID.items():
        if (legacy["motion_grid"]["block"], legacy["motion_grid"]["overlap"]) == (block, overlap):
            controls["mv_grid"] = step
            break
    options = engine.legacy_options(legacy, Fraction(24), Fraction(120), 8)
    stages = engine.refinements(options["analyse"]["refine"])
    controls["mv_refine"] = 0 if not stages else "legacy"
    if len(stages) == 1 and set(stages[0]) <= {"thsad"}:
        threshold = stages[0].get("thsad", 200)
        if type(threshold) is int and threshold > 0:
            controls["mv_refine"] = threshold
    controls["mv_radius"] = "legacy"
    for radius in range(4):
        candidate = _raw_options({**controls, "mv_radius": radius}, Fraction(24), Fraction(120), legacy["backend"] == "gpu")
        if _radius_fields(options) == _radius_fields(candidate):
            controls["mv_radius"] = radius
            break
    document["legacy"] = {"settings": legacy, "controls": copy.deepcopy(controls)}
    return document


class InvalidSetting(ValueError):
    def __init__(self, field: str, reason: ValueError) -> None:
        super().__init__(str(reason))
        self.field = field


def validate_fixed_rate(value: object) -> str:
    try:
        if type(value) is not str:
            raise ValueError("The fixed frame rate must be stored as text.")
        engine.target_rate(value)
        return value
    except ValueError as error:
        raise InvalidSetting("playback.fps", error) from error


def _section(document: engine.Record, key: str, defaults: Mapping[str, object], *ignored: str) -> engine.Record:
    message = "Unknown " + key + " settings"
    supplied = engine.record(document.get(key, {}), message)
    engine.need(set(supplied) <= set(defaults) | set(ignored), message)
    return {name: supplied.get(name, default) for name, default in defaults.items()}


def normalize_document(value: object) -> Document:
    fields = engine.record(value, "Settings document must be an object")
    if fields.get("schema", 1) == 1:
        return _migrate(fields)
    engine.need(fields.get("schema") == 2 and type(fields.get("schema")) is int, "Unsupported settings schema")
    engine.need(set(fields) <= {"schema", "interpolation", "playback", "preferences", "legacy"}, "Unknown settings document fields")
    playback = _section(fields, "playback", PLAYBACK_DEFAULTS, "profile")
    preferences = _section(fields, "preferences", PREFERENCE_DEFAULTS)
    controls = _document_controls(fields.get("interpolation", {}), "Legacy preservation belongs to the document")
    result: Document = {
        "schema": 2,
        "interpolation": controls,
        "playback": {
            "rate": engine.choice(playback["rate"], (*RATES, "fixed"), "frame rate mode"),
            "fps": validate_fixed_rate(playback["fps"]),
        },
        "preferences": {
            "new_files": engine.choice(preferences["new_files"], ("append", "replace", "ask"), "new-file behavior"),
            "after_start": engine.choice(preferences["after_start"], ("quit_app", "menu_bar", "keep_open"), "after-start behavior"),
        },
    }
    if "legacy" in fields:
        legacy = engine.closed(fields["legacy"], ("settings", "controls"), "legacy preservation")
        baseline = _document_controls(legacy["controls"], "Nested legacy settings are unavailable")
        result["legacy"] = {"settings": engine.legacy_settings(legacy["settings"]), "controls": baseline}
    engine.need("legacy" in result or "legacy" not in (controls["mv_refine"], controls["mv_radius"]), "Legacy control values require preserved legacy settings")
    engine.need(len(json.dumps(result, allow_nan=False).encode("utf-8")) <= MAX_DOCUMENT_SIZE, "Settings document is too large")
    return result


def load_document(path: str | Path | None = None) -> Document:
    if path is None or not Path(path).exists():
        return default_document()
    descriptor = os.open(path, os.O_RDONLY | os.O_NONBLOCK)
    with os.fdopen(descriptor, "rb") as stream:
        engine.need(stat.S_ISREG(os.fstat(stream.fileno()).st_mode), "Settings must be a regular file")
        raw = stream.read(MAX_DOCUMENT_SIZE + 1)
    return decode_document(raw)


def decode_document(raw: bytes) -> Document:
    engine.need(0 < len(raw) <= MAX_DOCUMENT_SIZE, "Settings document is too large or empty")
    return normalize_document(decode_saved_settings(raw))


def decode_saved_settings(raw: bytes) -> object:
    def pairs(items: list[tuple[str, object]]) -> engine.Record:
        result: engine.Record = {}
        for key, item in items:
            engine.need(key not in result, "Duplicate settings key")
            result[key] = item
        return result
    document: object = json.loads(raw.decode("utf-8"), object_pairs_hook=pairs)
    if engine.is_record(document) and document.get("schema") == 2:
        document.pop("stream", None)
    _upgrade_saved_profiles(document)
    return document


def _upgrade_saved_profiles(document: object) -> None:
    def upgrade_shader(section: object, key: str) -> None:
        if not engine.is_record(section):
            return
        shader = section.get(key)
        if type(shader) is int and 90 <= shader <= 100:
            section[key] = INTERPOLATION_DEFAULTS["fi_shader"]

    if not engine.is_record(document):
        return
    legacy = document.get("legacy")
    if document.get("schema") == 2:
        profiles = [(document.get("interpolation", document), "fi_shader")]
    else:
        profiles = [(document, "shader")]
    if engine.is_record(legacy):
        profiles.extend([(legacy.get("controls"), "fi_shader"), (legacy.get("settings"), "shader")])
    for profile, key in profiles:
        if engine.is_record(profile):
            upgrade_shader(profile, key)
            native = profile.get("native")
            if engine.is_record(native):
                upgrade_shader(native.get("smooth"), "algo")
                _upgrade_saved_gpu_options(native)


def _upgrade_saved_gpu_options(native: engine.Record) -> None:
    analysis = native.get("analyse")
    if engine.is_record(analysis):
        analysis.pop("gpuid", None)
    for stage in (analysis, native.get("smooth")):
        if engine.is_record(stage) and not engine.valid_gpu_stripe(stage.get("gpu_stripe")):
            stage.pop("gpu_stripe")


def save_document(path: str | Path, document: object) -> Document:
    result = normalize_document(document)
    settings = playback_settings(result)
    depth = settings["output_bits"] if type(settings["output_bits"]) is int else 8
    native_options(settings, Fraction(24), Fraction(120), depth)
    encoded = (json.dumps(result, indent=2, allow_nan=False) + "\n").encode("utf-8")
    engine.need(len(encoded) <= MAX_DOCUMENT_SIZE, "Settings document is too large")
    destination = Path(path)
    destination.parent.mkdir(parents=True, exist_ok=True)
    filename = None
    try:
        descriptor, filename = tempfile.mkstemp(prefix=".settings-", dir=destination.parent)
        with os.fdopen(descriptor, "wb") as stream:
            stream.write(encoded)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(filename, destination)
        filename = None
    finally:
        if filename is not None:
            os.unlink(filename)
    return result


def playback_settings(document: object) -> Settings:
    value = normalize_document(document)
    if "legacy" in value and value["interpolation"] == value["legacy"]["controls"]:
        return copy.deepcopy(value["legacy"]["settings"])
    settings: engine.Record = dict(value["interpolation"], schema=2)
    if "legacy" in value:
        settings["legacy"] = copy.deepcopy(value["legacy"])
    return validate_interpolation(settings)


def rate_argument(document: object) -> str:
    value = normalize_document(document)["playback"]
    return value["fps"] if value["rate"] == "fixed" else RATES[value["rate"]]


def effective_precision(value: Interpolation) -> int:
    native = value["native"]["super"]
    if "pel" in native:
        return engine.choice(native["pel"], (1, 2, 4), "native motion precision")
    precision = max(1, value["fi_precision"])
    legacy = value.get("legacy")
    if legacy and precision == max(1, legacy["controls"]["fi_precision"]):
        original = legacy["settings"]
        return engine.choice(original["native"]["super"].get("pel", original["motion_precision"]), (1, 2, 4), "native motion precision")
    return precision


def synthesis_bits(settings: object, width: int, height: int, source_bits: int, target: Fraction, *, gpu: bool | None = None) -> int:
    value = validate_interpolation(settings)
    selected = value["output_bits"]
    if selected == "auto":
        use_gpu = value["backend"] == "gpu" if gpu is None else gpu
        if not use_gpu and effective_precision(value) == 4:
            return 8
        limit = value["limit_10bit"]
        return 10 if source_bits >= 10 and (limit >= 1000 or limit > 0 and width * height * target <= 3840 * 2160 * limit) else 8
    if selected == "source":
        return 8 if source_bits <= 8 else 10 if source_bits <= 10 else 16
    return selected


def _raw_options(value: Controls, source: Fraction, target: Fraction, gpu: bool) -> engine.NativeOptions:
    pel = max(1, value["fi_precision"])
    step = value["mv_grid"]
    block, overlap = GRID[step]
    if step == 7 and value["mv_refine"]:
        overlap = 0
    if not gpu and step // (2 if value["mv_refine"] else 1) % 2:
        overlap = 0
    scene_mode = {1: 2, 2: 3, 3: 1, 4: 3, 5: 0}[value["fi_mode"]]
    if scene_mode == 2 and target / source < 2:
        scene_mode = 1
    legacy = engine.DEFAULT_SETTINGS.copy()
    legacy["interpolation_mode"] = scene_mode
    legacy["shader"] = 11 if value["fi_shader"] == 10 else value["fi_shader"]
    legacy["artifacts_masking"] = {"cover": 80 if value["fi_shader"] >= 21 else 100, "area": value["fi_masking"]}
    legacy["motion_precision"] = pel
    legacy["motion_grid"] = {"block": block, "overlap": overlap}
    legacy["decrease_grid_step"] = 1 if value["mv_refine"] else 0
    legacy["coarse_width"] = value["mv_coarsewidth"] if value["mv_coarsewidth"] > 100 else 1050
    legacy["scene_changes"] = "blend" if value["fi_scene_changes"] == 0 else "nearest"
    legacy["backend"] = "gpu" if gpu else "cpu"
    legacy["gpu_device"] = value["gpu_device"]
    legacy["native"] = {"super": {}, "analyse": {}, "smooth": {}}
    options = engine.legacy_options(legacy, source, target, 8, gpu=gpu)
    options["super"]["full"] = value["fi_precision"] >= 2
    analyse, smooth = options["analyse"], options["smooth"]
    analyse["exact"] = True
    analyse["vectors"] = 2 if value["fi_shader"] == 1 else 3
    main = engine.section(analyse, "main")
    search = engine.section(main, "search")
    coarse = engine.section(search, "coarse")
    search.update(type=4 if value["fi_precision"] == 0 else 2, distance=0 if value["fi_precision"] == 0 else -2 * pel)
    radius = 2 if value["mv_radius"] == "legacy" else value["mv_radius"]
    coarse.update(type=2 if radius < 2 else 4, distance=(-6, -6, -8, -12)[radius], satd=radius != 0)
    wide = value["mv_wide"]
    coarse["bad"] = {"sad": 2000 if wide >= 2 else 1000, "range": (0, -24, 24, -24)[wide]}
    main["penalty"] = {"lambda": value["search_lambda"], "plevel": value["search_plevel"]}
    threshold = 200 if value["mv_refine"] == "legacy" else value["mv_refine"]
    analyse["refine"] = [{"thsad": threshold}] if threshold else []
    smooth["gpu_qn"] = value["gpu_queues"]
    smooth["block"] = value["fi_shader"] == 10 and not gpu
    scene = engine.section(smooth, "scene")
    scene["adaptive"] = value["scene_adaptive"]
    scene["luma"] = value["scene_luma"]
    limits = engine.section(scene, "limits")
    limits.update(blocks=value["scene_blocks"], blocks13=value["scene_blocks13"],
                  ignore=value["scene_ignore"], zero=value["scene_zero"],
                  m1=value["scene_m1"], m2=value["scene_m2"], scene=value["scene_threshold"])
    if value["fi_mode"] == 2:
        limits.update(m1=0, m2=0)
    engine.section(smooth, "mask").update(area_sharp=value["mask_area_sharp"], area_blend=value["mask_area_blend"])
    return engine.merged_options(options, value["native"])


def _radius_fields(options: engine.NativeOptions) -> engine.Record:
    search = engine.section(options["analyse"], "main", "search")
    coarse = engine.section(search, "coarse")
    return {"type": search["type"], "distance": search["distance"], "coarse": {key: coarse[key] for key in ("type", "distance", "satd")}}


def _changed_options(before: engine.Record, after: engine.Record, base: engine.Record) -> engine.Record:
    result = copy.deepcopy(base)
    for key, value in after.items():
        if key not in before or before[key] != value:
            previous, original = before.get(key), result.get(key)
            if engine.is_record(value) and engine.is_record(previous) and engine.is_record(original):
                result[key] = _changed_options(previous, value, original)
            else:
                result[key] = copy.deepcopy(value)
    return result


def native_options(settings: object, source: object, target: object, bits: int, gpu: bool | None = None) -> engine.NativeOptions:
    if not engine.is_record(settings) or settings.get("schema") != 2:
        return engine.legacy_options(settings, source, target, bits, gpu)
    value = validate_interpolation(settings)
    source, target = engine.source_rate(source), engine.target_rate(target)
    engine.need(engine.native_timing(source, target), "Interpolation rates exceed native phase timing")
    engine.need(bits in (8, 10, 16), "Unsupported synthesis depth")
    engine.need(gpu is None or type(gpu) is bool, "GPU override must be boolean")
    gpu = value["backend"] == "gpu" if gpu is None else gpu
    engine.need("legacy" in value or "legacy" not in (value["mv_refine"], value["mv_radius"]), "Legacy control values require preserved legacy settings")
    options = _raw_options(value, source, target, gpu)
    if "legacy" in value:
        legacy = value["legacy"]
        original = engine.legacy_options(legacy["settings"], source, target, 8, gpu=gpu)
        baseline = _raw_options(validate_interpolation(legacy["controls"]), source, target, gpu)
        current = options
        options = {key: _changed_options(baseline[key], current[key], original[key]) for key in original}
        if value["mv_refine"] == "legacy" or legacy["controls"]["mv_refine"] == "legacy":
            selected = original if value["mv_refine"] == "legacy" else current
            options["analyse"]["refine"] = copy.deepcopy(selected["analyse"]["refine"])
        if value["mv_radius"] == "legacy" or legacy["controls"]["mv_radius"] == "legacy":
            selected = original if value["mv_radius"] == "legacy" else current
            main = engine.section(options["analyse"], "main")
            main["search"] = engine.merged(engine.section(main, "search"), _radius_fields(selected))
        options = engine.merged_options(options, value["native"])
    engine.validate_engine_options(options, bits, gpu, target / source)
    return options


class Option(TypedDict):
    value: str | int
    label: str


class _FieldDetails(TypedDict, total=False):
    options: list[Option]
    min: int
    max: int
    step: float
    help: str


class Field(_FieldDetails):
    path: str
    label: str
    kind: str
    group: str
    supported: bool


class Description(TypedDict):
    schema: Literal[2]
    defaults: Document
    fields: list[Field]
    limitations: list[str]


Choices = Iterable[tuple[Union[str, int], str]]


def describe_settings() -> Description:
    fields: list[Field] = []

    def field(path: str, label: str, kind: str, group: str = "Interpolation", options: Choices | None = None,
              *, supported: bool = True, min: int | None = None, max: int | None = None,
              step: float | None = None, help: str | None = None) -> None:
        item: Field = {"path": path, "label": label, "kind": kind, "group": group, "supported": supported}
        if options is not None:
            item["options"] = [{"value": value, "label": text} for value, text in options]
        if min is not None:
            item["min"] = min
        if max is not None:
            item["max"] = max
        if step is not None:
            item["step"] = step
        if help is not None:
            item["help"] = help
        fields.append(item)

    choices: dict[str, tuple[str, Choices]] = {
        "fi_mode": ("Frames interpolation mode", [(1, "2m — Minimum artifacts"), (2, "1.5m — Less artifacts"), (3, "1m — Average"), (4, "Adaptive"), (5, "Uniform — Maximum fluidity")]),
        "fi_shader": ("SVP shader", [(1, "1 — Fastest"), (2, "2 — Sharp"), (10, "10 — Blocks (CPU)"), (11, "11 — Simple Lite"), (13, "13 — Standard"), (21, "21 — Simple"), (22, "22 — Native 22"), (23, "23 — Complicated")]),
        "fi_precision": ("Motion vectors precision", [(0, "Fast pixel — Reduced super"), (1, "Pixel"), (2, "Half pixel"), (4, "Quarter pixel")]),
        "mv_grid": ("Motion vectors grid", [(value, str(value) + " pixel step") for value in GRID]),
        "mv_radius": ("Search radius", [*enumerate(("Small and fast", "Small", "Average", "Large")), ("legacy", "Legacy/custom — Preserve imported search")]),
        "mv_wide": ("Wide search", list(enumerate(("Disabled", "Standard", "Wide UMH", "Wide exhaustive")))),
        "fi_scene_changes": ("Processing of scene changes", [(0, "Blend adjacent frames"), (1, "Repeat frame")]),
        "output_bits": ("Synthesis depth", [("auto", "Automatic 10-bit policy"), (8, "8-bit"), (10, "10-bit"), (16, "16-bit"), ("source", "Preserve source depth")]),
        "dither": ("Conversion dithering", [(item, item.replace("_", " ").title()) for item in engine.DITHER_TYPES]),
        "backend": ("Rendering device", [("gpu", "GPU — OpenCL"), ("cpu", "CPU")]),
    }
    for key, (label, options) in choices.items():
        field("interpolation." + key, label, "choice", options=options)
    field("interpolation.fi_masking", "Artifacts masking", "integer", min=0, max=1000, step=1, help="Native mask area; 0 disables additional area masking. Official named-level thresholds have not been established.")
    field("interpolation.mv_refine", "Decrease grid step", "text", help="A positive integer SAD threshold enables one refinement stage; 0 disables refinement. The value legacy explicitly preserves imported custom or multiple stages and is available only for migrated settings.")
    field("interpolation.mv_coarsewidth", "Width of top coarse level", "integer", min=0, max=16384, step=1, help="Values up to 100 use the default 1050-pixel coarse width.")
    field("interpolation.fi_duplicates", "Duplicate frames removal", "choice", options=[(0, "Unavailable — Off")], supported=False, help=LIMITATIONS[1])
    labels = {"limit_10bit": "Automatic 10-bit limit", "gpu_device": "GPU device index", "gpu_queues": "GPU queues", "processing_threads": "Processing threads", "scene_adaptive": "Adaptive mode thresholds", "scene_blocks": "Scene block threshold", "scene_blocks13": "Scene block threshold 13", "scene_ignore": "Ignored scene blocks", "scene_zero": "Zero-vector scene threshold", "scene_m1": "Scene threshold m1", "scene_m2": "Scene threshold m2", "scene_threshold": "Scene change threshold", "scene_luma": "Scene luma", "mask_area_sharp": "Mask area sharpness", "mask_area_blend": "Mask area blend", "search_lambda": "Search coherence", "search_plevel": "Search coherence scaling"}
    defaults: Mapping[str, object] = INTERPOLATION_DEFAULTS
    for key, label in labels.items():
        integer = type(defaults[key]) is int
        maximum = 8 if key == "gpu_queues" else 99 if key == "processing_threads" else 1 if key == "mask_area_blend" else 5 if key == "scene_luma" else 100 if key in ("mask_area_sharp", "search_plevel") else 1000 if key == "search_lambda" else 100000
        field("interpolation." + key, label, "integer" if integer else "number", "Advanced",
              min=1 if key == "gpu_queues" else 0, max=maximum, step=1 if integer else 0.1,
              supported=key not in ("scene_blocks13", "scene_ignore"))
    for key, label in (("buffered_frames", "mpv buffered frames"), ("concurrent_frames", "mpv concurrent frames")):
        field("interpolation." + key, label, "text", "Advanced", help="auto or a positive integer; use auto unless tuning against the installed mpv.")
    field("playback.rate", "Target frame rate", "choice", "Playback", [(key, label) for key, label in (("monitor", "Monitor refresh rate"), ("monitor_half", "Half monitor refresh"), ("monitor_third", "One-third monitor refresh"), ("source_2", "Source ×2"), ("source_2_5", "Source ×2.5"), ("source_3", "Source ×3"), ("source_4", "Source ×4"), ("source_5", "Source ×5"), ("fixed", "Fixed FPS"))])
    field("playback.fps", "Fixed FPS", "text", "Playback", help="A positive integer, decimal or fraction, such as 120000/1001.")
    field("playback.exact", "Exact", "boolean", "Playback")
    field("playback.fast_level", "Fast level", "choice", "Playback", [(0, "Off"), (1, "1"), (2, "2"), (3, "3")])
    field("preferences.new_files", "New files during playback", "choice", "Behavior", [("append", "Add to Queue"), ("replace", "Replace Playlist"), ("ask", "Ask Every Time")])
    field("preferences.after_start", "After Playback Starts", "choice", "Behavior", [("quit_app", "Quit App"), ("menu_bar", "Move to Menu Bar"), ("keep_open", "Keep Window Open")])
    return {"schema": 2, "defaults": default_document(), "fields": fields, "limitations": list(LIMITATIONS)}
