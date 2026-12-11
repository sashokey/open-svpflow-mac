import argparse
import ctypes
import os
from pathlib import Path
import shutil
import tempfile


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
        finally:
            api.osvp_destroy(context)
    print("PASS: incomplete plugin pair is isolated and C API initialization can retry")


if __name__ == "__main__":
    main()
