from collections.abc import Mapping
from fractions import Fraction
from importlib.machinery import ModuleSpec, SourceFileLoader
from importlib.util import module_from_spec
from pathlib import Path
from typing import Protocol, runtime_checkable

import vapoursynth as vs


@runtime_checkable
class Policy(Protocol):
    PLUGIN_NAMES: tuple[str, str]
    DEFAULT_SETTINGS: Mapping[str, object]

    def encode_payload(self, value: Mapping[str, object]) -> str: ...
    def validate_settings(self, value: object) -> Mapping[str, object]: ...
    def engine_options(self, settings: Mapping[str, object], source: Fraction,
                       target: Fraction, bits: int) -> dict[str, str]: ...


@runtime_checkable
class VideoGraph(Protocol):
    policy: Policy

    def load_plugins(self, core: vs.Core, directory: Path) -> None: ...
    def prepare_clip(self, clip: vs.VideoNode, output_bits: str | int = 8, dither: str = "ordered",
                     compatibility: str = "legacy") -> tuple[vs.VideoNode, vs.VideoNode]: ...
    def interpolate(self, clip: vs.VideoNode, settings: Mapping[str, object], source: Fraction, target: Fraction,
                    directory: Path, gpu: bool | None = None) -> vs.VideoNode: ...
    def bootstrap(self, clip: vs.VideoNode, nominal_fps: int, refresh: int, payload: str) -> vs.VideoNode: ...
    def metadata_updates(self, props: Mapping[str, object]) -> dict[str, int]: ...


def load_graph(path: Path) -> VideoGraph:
    loader = SourceFileLoader("graph", str(path))
    spec = ModuleSpec(loader.name, loader, origin=str(path))
    spec.has_location = True
    graph = module_from_spec(spec)
    loader.exec_module(graph)
    return checked_graph(graph, path)


def checked_graph(graph: object, path: Path) -> VideoGraph:
    if not isinstance(graph, VideoGraph) or not isinstance(graph.policy, Policy):
        raise ImportError(f"Incomplete graph interface in {path}")
    return graph


def video_format(clip: vs.VideoNode) -> vs.VideoFormat:
    if clip.format is None:
        raise AssertionError("Expected fixed video format")
    return clip.format


def integer_property(frame: vs.VideoFrame, key: str) -> int:
    value = frame.props[key]
    if type(value) is not int:
        raise AssertionError(f"Expected integer frame property {key}")
    return value
