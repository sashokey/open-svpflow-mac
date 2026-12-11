import base64
import json
import math
import os
from pathlib import Path
import re
import stat
import tempfile

if __package__:
    from . import settings_api, svp_engine
else:
    import settings_api
    import svp_engine


DEFAULT_SETTINGS = svp_engine.DEFAULT_SETTINGS
DITHER_TYPES = svp_engine.DITHER_TYPES
NATIVE_INT_MAX = svp_engine.NATIVE_INT_MAX
bounded_int = svp_engine.bounded_int
closed = svp_engine.closed
need = svp_engine.need
source_rate = svp_engine.source_rate
target_rate = svp_engine.target_rate
select_rate = svp_engine.select_rate
PLUGIN_NAMES = ("libsvpflow1_vs.dylib", "libsvpflow2_vs.dylib")


def validate_settings(value):
    if type(value) is dict and value.get("schema") == 2:
        return settings_api.validate_interpolation(value)
    return svp_engine.legacy_settings(value)


def engine_options(settings, source, target, bits, gpu=None):
    options = settings_api.native_options(settings, source, target, bits, gpu)
    return {key: json.dumps(item, separators=(",", ":"), allow_nan=False) for key, item in options.items()}


def read_settings(path):
    descriptor = os.open(path, os.O_RDONLY | os.O_NONBLOCK)
    with os.fdopen(descriptor, "rb") as stream:
        need(stat.S_ISREG(os.fstat(stream.fileno()).st_mode), "Settings must be a regular file")
        data = stream.read(65537)
    need(0 < len(data) <= 65536, "Settings must contain at most 65536 bytes")
    def pairs(items):
        result = {}
        for key, value in items:
            need(key not in result, "Duplicate settings key")
            result[key] = value
        return result
    return validate_settings(json.loads(data.decode("utf-8"), object_pairs_hook=pairs))


def plugin_paths(directory):
    directory = Path(directory).expanduser().resolve()
    paths = [directory / name for name in PLUGIN_NAMES]
    need(all(path.is_file() for path in paths), "Both native plugins are required; pass --plugin-dir")
    return paths


def encode_payload(value):
    token = base64.urlsafe_b64encode(json.dumps(value, separators=(",", ":"), allow_nan=False).encode("utf-8")).decode("ascii")
    need(len(token) <= 131072, "Graph settings payload exceeds 131072 bytes")
    return token


def decode_payload(value):
    need(type(value) is str and value, "Invalid graph settings payload")
    if value.startswith("{"):
        return decode_player_payload(value)
    need(len(value) <= 131072, "Invalid graph settings payload")
    data = json.loads(base64.b64decode(value.encode("ascii"), altchars=b"-_", validate=True))
    need(type(data) is dict, "Invalid graph payload")
    data.pop("profile", None)
    fields = ("schema", "plugins", "settings", "fps")
    if "attempt" in data:
        bounded_int(data["attempt"], 1, NATIVE_INT_MAX, "playback attempt")
        fields += ("attempt",)
    if "stream" in data:
        need(data["stream"] is True, "Invalid graph output")
        fields += ("stream",)
    closed(data, fields, "graph payload")
    need(type(data["schema"]) is int and data["schema"] == 1, "Unsupported graph settings payload")
    data["settings"] = validate_settings(data["settings"])
    need(type(data["plugins"]) is str and type(data["fps"]) is str, "Invalid graph paths or rate")
    return data


def decode_player_payload(value):
    need(len(value) <= 6 * 131072 + 4096, "Invalid graph settings payload")
    data = json.loads(value)
    closed(data, ("schema", "plugins", "document", "attempt"), "graph payload")
    need(type(data["schema"]) is int and data["schema"] == 2, "Unsupported graph settings payload")
    need(type(data["plugins"]) is str and type(data["document"]) is str, "Invalid graph settings document")
    attempt = data["attempt"]
    bounded_int(attempt, 1, NATIVE_INT_MAX, "playback attempt")
    try:
        document = settings_api.decode_document(data["document"].encode("utf-8"))
    except ValueError as error:
        write_graph_report(attempt, {"message": str(error)})
        raise
    return {"schema": 2, "plugins": data["plugins"], "attempt": attempt,
            "settings": settings_api.playback_settings(document), "fps": settings_api.rate_argument(document)}


def graph_attempt(attempt):
    directory = os.environ.get("OPEN_SVPFLOW_GRAPH_DIR")
    if attempt is None and directory is not None:
        attempt = int((Path(directory) / "cli-attempt").read_text())
        bounded_int(attempt, 1, NATIVE_INT_MAX, "playback attempt")
    return attempt


def write_graph_report(attempt, result):
    directory = os.environ.get("OPEN_SVPFLOW_GRAPH_DIR")
    if directory is None or attempt is None:
        return
    path = Path(directory) / f"graph-{attempt}.json"
    with tempfile.NamedTemporaryFile(dir=path.parent, mode="w", encoding="utf-8", delete=False) as stream:
        temporary = Path(stream.name)
        try:
            json.dump(result, stream, allow_nan=False)
            stream.flush()
            os.replace(temporary, path)
        finally:
            temporary.unlink(missing_ok=True)


def input_video_graph(scale="scale=w=iw:h=ih"):
    formats = "|".join("yuv" + chroma + "p" + depth for chroma in ("420", "422", "444") for depth in ("", "9le", "10le", "12le", "14le", "16le"))
    matrices = "bt709|bt2020nc|bt2020c|smpte170m|bt470bg|smpte240m|fcc|ycgco|ictcp"
    return scale + ",format=pix_fmts=" + formats + ":color_spaces=" + matrices + ":color_ranges=tv|pc"


def interpolation_filters(graph, plugins, settings, fps="auto", *, attempt=None, stream_size=None):
    settings = validate_settings(settings)
    plugins = plugin_paths(plugins)[0].parent
    graph = Path(graph).resolve()
    need(graph.is_file(), "VapourSynth graph is unavailable")
    if fps != "auto" and fps not in ("monitor/2", "monitor/3") and not str(fps).startswith("source*"):
        target_rate(fps)
    payload = {"schema": 1, "plugins": str(plugins), "settings": settings, "fps": str(fps)}
    if attempt is not None:
        payload["attempt"] = attempt
    if stream_size is not None:
        payload["stream"] = True
    token = encode_payload(payload)
    filename = str(graph)
    quoted = "%" + str(len(filename.encode("utf-8"))) + "%" + filename
    quoted_token = "%" + str(len(token)) + "%" + token
    if stream_size is None:
        input_graph = input_video_graph()
    else:
        width, height = stream_size
        scale = (f"scale=w='min(iw,{width})':h='min(ih,{height})':force_original_aspect_ratio=decrease:"
                 "force_divisible_by=2:reset_sar=1:out_color_matrix=bt709:out_range=tv:"
                 "out_primaries=bt709:out_transfer=bt709:intent=perceptual")
        input_graph = input_video_graph(scale)
    normalizer = "@svp-input:lavfi=[" + input_graph + "]"
    buffer_options = "".join(":" + option.replace("_", "-") + "=" + str(settings[option]) for option in ("buffered_frames", "concurrent_frames") if settings[option] != "auto")
    return normalizer + ",@svp-interpolate:vapoursynth=file=" + quoted + buffer_options + ":user-data=" + quoted_token


def media_source(movie):
    text = str(movie)
    need(text and not any(ord(char) < 32 for char in text), "A movie source without control characters is required")
    media = text
    if text != "-" and re.match(r"^[A-Za-z][A-Za-z0-9+.-]*:", text) is None:
        media = Path(text).expanduser().resolve()
        need(media.is_file(), "A readable local movie file is required")
    return str(media)


def build_command(mpv, movie, graph, plugins, settings, fps="auto", extra=(), start=None, duration=None, *, attempt=None):
    need(type(mpv) is str and mpv, "External mpv executable is required")
    media = media_source(movie)
    argv = [mpv, "--hr-seek-framedrop=no"]
    wrapper_filter = "--vf-add=" + interpolation_filters(graph, plugins, settings, fps, attempt=attempt)
    for value, name in ((start, "start"), (duration, "length")):
        if value is not None:
            need(type(value) in (int, float) and math.isfinite(value) and value >= 0 and (name != "length" or value > 0), "Invalid playback time bound")
            argv.append("--" + name + "=" + str(value))
    extra = tuple(extra)
    need(all(type(arg) is str and arg.startswith("--") and not any(ord(char) < 32 for char in arg) for arg in extra), "Extra mpv options must begin with --")
    insertion = max((index + 1 for index, arg in enumerate(extra) if arg.startswith("--vf=")), default=0)
    argv.extend(extra[:insertion])
    argv.append(wrapper_filter)
    argv.extend(extra[insertion:])
    return argv + ["--", media]
