import argparse
import ctypes
import os
from pathlib import Path
import shutil
import tempfile


class VideoInfo(ctypes.Structure):
    def __init__(self, pixel_format: int, width: int, height: int, numerator: int, denominator: int, frames: int) -> None:
        super().__init__(pixel_format, width, height, numerator, denominator, frames)


VideoInfo._fields_ = [
    ("format", ctypes.c_int32), ("width", ctypes.c_int32), ("height", ctypes.c_int32),
    ("fps_num", ctypes.c_int64), ("fps_den", ctypes.c_int64), ("num_frames", ctypes.c_int32),
]


ReadFrame = ctypes.CFUNCTYPE(ctypes.c_int32, ctypes.c_void_p, ctypes.c_int32,
                            ctypes.POINTER(ctypes.c_void_p), ctypes.POINTER(ctypes.c_ssize_t))


def check_sparse_access(api: ctypes.CDLL, context: int) -> None:
    reads: list[int] = []

    def read(_: int | None, index: int, planes: ctypes._Pointer[ctypes.c_void_p],
             strides: ctypes._Pointer[ctypes.c_ssize_t]) -> int:
        reads.append(index)
        if index == 3:
            return 1
        for plane, height in enumerate((16, 8, 8)):
            address: object = planes[plane]
            stride: object = strides[plane]
            width = 16 if plane == 0 else 8
            if not isinstance(address, int) or not address or not isinstance(stride, int) or stride < width:
                return 1
            for row in range(height):
                ctypes.memset(address + row * stride, index, width)
        return 0

    info = VideoInfo(0, 16, 16, 24, 1, 101)
    callback = ReadFrame(read)
    source: object = api.osvp_source(context, ctypes.byref(info), callback, None, None)
    assert isinstance(source, int) and source, last_error(api)
    try:
        api.osvp_clip_set_end(source, 100)
        frame: object = api.osvp_get_frame(source, 100)
        assert isinstance(frame, int) and frame, (last_error(api), reads)
        try:
            assert reads == [100], reads
            plane: object = api.osvp_frame_data(frame, 0)
            if not isinstance(plane, ctypes.POINTER(ctypes.c_uint8)) or ctypes.cast(plane, ctypes.c_void_p).value is None:
                raise AssertionError("Missing luma plane")
            pixel: object = plane[0]
            assert pixel == 100
        finally:
            api.osvp_frame_free(frame)
        api.osvp_clip_set_end(source, 3)
        failed: object = api.osvp_get_frame(source, 3)
        error: object = api.osvp_error_callback()
        assert failed is None
        assert error == 1
    finally:
        api.osvp_clip_free(source)


def last_error(api: ctypes.CDLL) -> bytes:
    message: object = api.osvp_error()
    if not isinstance(message, bytes):
        raise ValueError("Invalid error response")
    return message


def load_api(directory: Path) -> ctypes.CDLL:
    api = ctypes.CDLL(str(directory / "libopen_svpflow.dylib"))
    api.osvp_gpu_info.argtypes = [ctypes.c_int32, ctypes.c_void_p]
    api.osvp_gpu_info.restype = ctypes.c_int32
    api.osvp_create.argtypes = [ctypes.c_char_p]
    api.osvp_create.restype = ctypes.c_void_p
    api.osvp_destroy.argtypes = [ctypes.c_void_p]
    api.osvp_destroy.restype = None
    api.osvp_error.argtypes = []
    api.osvp_error.restype = ctypes.c_char_p
    api.osvp_error_callback.argtypes = []
    api.osvp_error_callback.restype = ctypes.c_int32
    byte_pointer = ctypes.POINTER(ctypes.c_uint8)
    api.osvp_mask_create.argtypes = [byte_pointer, ctypes.c_int32, ctypes.c_int32]
    api.osvp_mask_create.restype = ctypes.c_int64
    api.osvp_mask_free.argtypes = [ctypes.c_int64]
    api.osvp_mask_free.restype = None
    ptr = ctypes.c_void_p
    info_pointer = ctypes.POINTER(VideoInfo)
    api.osvp_source.argtypes = [ptr, info_pointer, ReadFrame, ptr, ptr]
    api.osvp_source.restype = ptr
    api.osvp_clip_set_end.argtypes = [ptr, ctypes.c_int32]
    api.osvp_clip_set_end.restype = None
    api.osvp_get_frame.argtypes = [ptr, ctypes.c_int32]
    api.osvp_get_frame.restype = ptr
    api.osvp_frame_data.argtypes = [ptr, ctypes.c_int32]
    api.osvp_frame_data.restype = byte_pointer
    for release in (api.osvp_clip_free, api.osvp_frame_free):
        release.argtypes = [ptr]
        release.restype = None
    return api


class GpuInfo(ctypes.Structure):
    size: int
    index: int

    def __init__(self) -> None:
        super().__init__()
        self.size = ctypes.sizeof(self)


GpuInfo._fields_ = [
    ("size", ctypes.c_uint32), ("index", ctypes.c_int32),
    ("vendor", ctypes.c_uint32), ("units", ctypes.c_uint32),
    ("unified", ctypes.c_int32), ("flags", ctypes.c_uint32),
    ("name", ctypes.c_char * 256), ("driver", ctypes.c_char * 128),
    ("uuid", ctypes.c_ubyte * 16), ("pci", ctypes.c_uint32 * 4),
]


def check_gpu_devices(api: ctypes.CDLL) -> None:
    count: object = api.osvp_gpu_info(0, None)
    assert isinstance(count, int) and count > 0, "No GPU reported"
    devices: set[int] = set()
    for rank in range(count):
        info = GpuInfo()
        status: object = api.osvp_gpu_info(rank, ctypes.byref(info))
        assert status == 1 and info.size == ctypes.sizeof(info)
        assert info.index >= 0 and info.index not in devices
        devices.add(info.index)
    short = GpuInfo()
    short.size = ctypes.sizeof(short) - 1
    rejected: object = api.osvp_gpu_info(0, ctypes.byref(short))
    assert rejected == 0 and short.size == ctypes.sizeof(short) - 1


class Options(argparse.Namespace):
    plugin_dir: Path


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--plugin-dir", type=Path, required=True)
    directory = parser.parse_args(namespace=Options()).plugin_dir.resolve()
    api = load_api(directory)
    check_gpu_devices(api)
    pixels = (ctypes.c_uint8 * 4)(0, 0, 255, 255)
    with tempfile.TemporaryDirectory() as folder:
        shutil.copyfile(directory / "libsvpflow2_vs.dylib", Path(folder) / "libsvpflow1_vs.dylib")
        invalid: object = api.osvp_create(os.fsencode(folder))
        if invalid is not None or b"libsvpflow2_vs" not in last_error(api):
            raise AssertionError("Expected the missing second plugin to prevent initialization")
        rejected: object = api.osvp_mask_create(pixels, 2, 2)
        if rejected != 0:
            raise AssertionError("Partial initialization exposed the mask callback")
    for _ in range(2):
        context: object = api.osvp_create(os.fsencode(directory))
        if not isinstance(context, int) or not context:
            raise AssertionError(last_error(api))
        try:
            mask: object = api.osvp_mask_create(pixels, 2, 2)
            if not isinstance(mask, int) or not mask:
                raise AssertionError(last_error(api))
            api.osvp_mask_free(mask)
            check_sparse_access(api, context)
        finally:
            api.osvp_destroy(context)
    print("PASS: incomplete plugin pair is isolated and C API initialization can retry")


if __name__ == "__main__":
    main()
