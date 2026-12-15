from collections.abc import Callable, Iterator, MutableMapping, Sequence
from fractions import Fraction
from types import TracebackType
from typing import TypedDict

GRAY: int
RGB: int
YUV: int
INTEGER: int
RANGE_LIMITED: int
RANGE_FULL: int
GRAY8: int
GRAY16: int
RGB24: int
RGB48: int
RGBS: int
YUV420P8: int
YUV420P10: int
YUV420P12: int
YUV420P16: int
YUV422P8: int
YUV444P8: int
YUV444P10: int
YUV444P16: int

class Error(Exception): ...

class APIVersion:
    api_major: int

__api_version__: APIVersion

class VideoFormat:
    id: int
    name: str
    bits_per_sample: int
    subsampling_w: int
    subsampling_h: int
    color_family: int
    sample_type: int

class Plane:
    def __bytes__(self) -> bytes: ...
    def __getitem__(self, pixel: tuple[int, int]) -> int | float: ...
    def __setitem__(self, pixel: tuple[int, int], value: float) -> None: ...

class VideoFrame:
    width: int
    height: int
    format: VideoFormat
    props: MutableMapping[str, object]
    def __enter__(self) -> VideoFrame: ...
    def __exit__(self, kind: type[BaseException] | None, exc: BaseException | None, tb: TracebackType | None) -> None: ...
    def copy(self) -> VideoFrame: ...
    def __getitem__(self, index: int) -> Plane: ...
    def __iter__(self) -> Iterator[Plane]: ...

class VideoNode:
    width: int
    height: int
    num_frames: int
    fps: Fraction
    fps_num: int
    fps_den: int
    node_name: str
    format: VideoFormat | None
    def __getitem__(self, frames: slice[int | None, int | None, int | None]) -> VideoNode: ...
    def __add__(self, other: VideoNode) -> VideoNode: ...
    def get_frame(self, index: int) -> VideoFrame: ...
    def frames(self) -> Iterator[VideoFrame]: ...
    def set_output(self, index: int = ...) -> None: ...

class Plugin:
    identifier: str
    plugin_path: str | None

class Standard:
    def LoadPlugin(self, *, path: str) -> None: ...
    def BlankClip(self, clip: VideoNode | None = ..., *, width: int, height: int, format: int, length: int = ..., fpsnum: int = ..., fpsden: int = ..., color: Sequence[float] | None = ...) -> VideoNode: ...
    def FrameEval(self, clip: VideoNode, evaluate: Callable[[int, VideoFrame], VideoNode], *, prop_src: VideoNode) -> VideoNode: ...
    def ModifyFrame(self, clip: VideoNode, *, clips: VideoNode, selector: Callable[[int, VideoFrame], VideoFrame]) -> VideoNode: ...
    def SetFrameProps(self, clip: VideoNode, **properties: int | bytes) -> VideoNode: ...
    def RemoveFrameProps(self, clip: VideoNode, *, props: list[str]) -> VideoNode: ...
    def AssumeFPS(self, clip: VideoNode, *, fpsnum: int, fpsden: int) -> VideoNode: ...
    def StackHorizontal(self, clips: list[VideoNode]) -> VideoNode: ...
    def StackVertical(self, clips: list[VideoNode]) -> VideoNode: ...
    def Splice(self, clips: list[VideoNode]) -> VideoNode: ...
    def CropAbs(self, clip: VideoNode, *, width: int, height: int, top: int = ..., left: int = ...) -> VideoNode: ...

class Converter:
    def __call__(self, clip: VideoNode, *, width: int = ..., height: int = ..., format: int, dither_type: str = ..., matrix: int = ..., matrix_in_s: str = ..., range_s: str = ...) -> VideoNode: ...

class Resize:
    Spline36: Converter
    Point: Converter
    Bicubic: Converter

class Analysis(TypedDict):
    clip: VideoNode
    data: int

class Motion:
    def Super(self, clip: VideoNode, options: str) -> Analysis: ...
    def Analyse(self, clip: VideoNode, data: int, source: VideoNode, options: str) -> Analysis: ...

class Synthesis:
    def SmoothFps(self, clip: VideoNode, reference: VideoNode, data: int, vectors: VideoNode, motion: int, options: str) -> VideoNode: ...

class Core:
    std: Standard
    resize: Resize
    svp1: Motion
    svp2: Synthesis
    max_cache_size: int
    num_threads: int
    def plugins(self) -> Iterator[Plugin]: ...
    def get_video_format(self, id: int) -> VideoFormat: ...
    def query_video_format(self, family: int, sample: int, bits: int, horizontal: int, vertical: int) -> VideoFormat: ...

class VideoOutputTuple:
    clip: VideoNode

class AudioNode: ...

core: Core
def get_output(index: int) -> VideoOutputTuple | AudioNode: ...
def clear_output(index: int) -> None: ...
