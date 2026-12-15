import hashlib
import os
from pathlib import Path
import shutil
import sys


DEVELOPER = Path("/Applications/Xcode.app/Contents/Developer")
PLATFORM = DEVELOPER / "Platforms/MacOSX.platform/Developer"
SDK = PLATFORM / "SDKs/MacOSX.sdk"
APPLE_TOOLS = DEVELOPER / "Toolchains/XcodeDefault.xctoolchain/usr"
RUST_TARGET = "aarch64-apple-darwin"
SYSTEM_PATH = "/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin"


def file_digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def tree_digest(directory):
    if not directory.is_dir() or directory.is_symlink():
        raise ValueError(f"Invalid tool directory: {directory}")
    digest = hashlib.sha256()
    for path in sorted(directory.rglob("*")):
        name = path.relative_to(directory).as_posix()
        if path.is_symlink():
            value = "link " + os.readlink(path)
        elif path.is_file():
            value = file_digest(path)
        elif path.is_dir():
            continue
        else:
            raise ValueError(f"Unexpected tool entry: {path}")
        digest.update(f"{value}  {name}\n".encode())
    return digest.hexdigest()


def check_digest(path, expected):
    actual = tree_digest(path) if path.is_dir() else file_digest(path)
    if actual != expected:
        raise ValueError(f"SHA-256 mismatch for {path}")


def executable(name, expected):
    candidate = shutil.which(str(name))
    if not candidate:
        raise FileNotFoundError(f"Missing tool: {name}")
    path = Path(candidate).resolve(strict=True)
    check_digest(path, expected)
    return path


def rust_files(root):
    return {
        "rustc": root / "bin/rustc",
        "cargo": root / "bin/cargo",
        "rustdoc": root / "bin/rustdoc",
        "rust_llvm": root / "lib/libLLVM.dylib",
        "rust_driver": next((root / "lib").glob("librustc_driver-*.dylib")),
        "rust_target": root / "lib/rustlib" / RUST_TARGET,
        "rust_material": root / "share/doc/rust/COPYRIGHT-library.html",
    }


def build_environment(work, rust):
    home = work / "home"
    return {
        "PATH": SYSTEM_PATH,
        "HOME": str(home),
        "CFFIXED_USER_HOME": str(home),
        "TMPDIR": str(work / "tmp"),
        "LC_ALL": "C",
        "DEVELOPER_DIR": str(DEVELOPER),
        "SDKROOT": str(SDK),
        "CARGO_HOME": str(work / "cargo"),
        "CARGO_INCREMENTAL": "0",
        "RUSTC": str(rust / "bin/rustc"),
        "RUSTDOC": str(rust / "bin/rustdoc"),
        "DYLD_FALLBACK_LIBRARY_PATH": str(rust / "lib"),
        "PYTHONDONTWRITEBYTECODE": "1",
        "PYTHONWARNINGS": "error",
        "HOMEBREW_NO_AUTO_UPDATE": "1",
        "HOMEBREW_NO_ANALYTICS": "1",
    }


class Toolchain:
    def __init__(self, pins, work, verify):
        self.pins = pins
        self.work = work
        self.rust = executable("rustc", pins["rustc"]).parent.parent
        self.cargo = self.rust / "bin/cargo"
        self.env = build_environment(work, self.rust)
        self.check_rust()
        self.check_apple()
        check_digest(Path(sys.executable).resolve(), pins["python"])
        for path, digest in pins["executables"].items():
            executable(path, digest)
        if verify:
            self.node = executable("node", pins["node"])
            for path, digest in pins["test_binaries"].items():
                executable(path, digest)

    def check_apple(self):
        for name, path in (("sdk", SDK), ("apple_tools", APPLE_TOOLS), ("platform_tools", PLATFORM / "usr")):
            check_digest(path, self.pins[name])

    def check_rust(self):
        for name, path in rust_files(self.rust).items():
            check_digest(path, self.pins[name])
        for directory in (self.work, *self.work.parents):
            if any((directory / ".cargo" / name).exists() for name in ("config", "config.toml")):
                raise ValueError(f"Unexpected enclosing Cargo configuration in {directory}")

    def prepare(self):
        for directory in ("home", "tmp", "cargo"):
            (self.work / directory).mkdir(mode=0o700)
