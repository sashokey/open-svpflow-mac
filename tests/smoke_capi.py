import argparse
import ctypes
import os
from pathlib import Path
import shutil
import tempfile


class VideoInfo(ctypes.Structure):
    _fields_ = [
        ("format", ctypes.c_int32), ("width", ctypes.c_int32), ("height", ctypes.c_int32),
        ("fps_num", ctypes.c_int64), ("fps_den", ctypes.c_int64), ("num_frames", ctypes.c_int32),
    ]


ReadFrame = ctypes.CFUNCTYPE(ctypes.c_int32, ctypes.c_void_p, ctypes.c_int32,
                            ctypes.POINTER(ctypes.c_void_p), ctypes.POINTER(ctypes.c_ssize_t))


def check_sparse_access(api, context):
    reads = []

    @ReadFrame
    def read(_, index, planes, strides):
        reads.append(index)
        if index == 3:
            return 1
        for plane, height in enumerate((16, 8, 8)):
            ctypes.memset(planes[plane], index, strides[plane] * height)
        return 0

    info = VideoInfo(0, 16, 16, 24, 1, 101)
    source = api.osvp_source(context, ctypes.byref(info), read, None, None)
    assert source, api.osvp_error()
    try:
        api.osvp_clip_set_end(source, 100)
        frame = api.osvp_get_frame(source, 100)
        assert frame, (api.osvp_error(), reads)
        try:
            assert reads == [100], reads
            assert api.osvp_frame_data(frame, 0)[0] == 100
        finally:
            api.osvp_frame_free(frame)
        api.osvp_clip_set_end(source, 3)
        assert not api.osvp_get_frame(source, 3)
        assert api.osvp_error_callback() == 1
    finally:
        api.osvp_clip_free(source)


def load_api(directory):
    api = ctypes.CDLL(str(directory / "libopen_svpflow.dylib"))
    api.osvp_create.argtypes = [ctypes.c_char_p]
    api.osvp_create.restype = ctypes.c_void_p
    api.osvp_destroy.argtypes = [ctypes.c_void_p]
    api.osvp_destroy.restype = None
    api.osvp_error.restype = ctypes.c_char_p
    api.osvp_mask_create.argtypes = [ctypes.POINTER(ctypes.c_uint8), ctypes.c_int32, ctypes.c_int32]
    api.osvp_mask_create.restype = ctypes.c_int64
    api.osvp_mask_free.argtypes = [ctypes.c_int64]
    api.osvp_mask_free.restype = None
    ptr = ctypes.c_void_p
    api.osvp_source.argtypes = [ptr, ctypes.POINTER(VideoInfo), ReadFrame, ptr, ptr]
    api.osvp_source.restype = ptr
    api.osvp_clip_set_end.argtypes = [ptr, ctypes.c_int32]
    api.osvp_clip_set_end.restype = None
    api.osvp_get_frame.argtypes = [ptr, ctypes.c_int32]
    api.osvp_get_frame.restype = ptr
    api.osvp_frame_data.argtypes = [ptr, ctypes.c_int32]
    api.osvp_frame_data.restype = ctypes.POINTER(ctypes.c_uint8)
    for release in (api.osvp_clip_free, api.osvp_frame_free):
        release.argtypes = [ptr]
        release.restype = None
    return api


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--plugin-dir", type=Path, required=True)
    directory = parser.parse_args().plugin_dir.resolve()
    api = load_api(directory)
    pixels = (ctypes.c_uint8 * 4)(0, 0, 255, 255)
    with tempfile.TemporaryDirectory() as folder:
        shutil.copyfile(directory / "libsvpflow2_vs.dylib", Path(folder) / "libsvpflow1_vs.dylib")
        if api.osvp_create(os.fsencode(folder)) or b"libsvpflow2_vs" not in api.osvp_error():
            raise AssertionError("Expected the missing second plugin to prevent initialization")
        if api.osvp_mask_create(pixels, 2, 2):
            raise AssertionError("Partial initialization exposed the mask callback")
    for _ in range(2):
        context = api.osvp_create(os.fsencode(directory))
        if not context:
            raise AssertionError(api.osvp_error())
        try:
            mask = api.osvp_mask_create(pixels, 2, 2)
            if not mask:
                raise AssertionError(api.osvp_error())
            api.osvp_mask_free(mask)
            check_sparse_access(api, context)
        finally:
            api.osvp_destroy(context)
    print("PASS: incomplete plugin pair is isolated and C API initialization can retry")


if __name__ == "__main__":
    main()
