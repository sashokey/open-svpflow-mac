import hashlib
import os
from pathlib import Path
import shutil
import sys
from typing import Literal

from build_types import Archive, ToolPins
from check_tools import check_version, install_magick, install_node, obtain, prepare_tools, unpack


DEVELOPER = Path("/Applications/Xcode.app/Contents/Developer")
PLATFORM = DEVELOPER / "Platforms/MacOSX.platform/Developer"
SDK = PLATFORM / "SDKs/MacOSX.sdk"
APPLE_TOOLS = DEVELOPER / "Toolchains/XcodeDefault.xctoolchain/usr"
RUST_TARGET = "aarch64-apple-darwin"
SYSTEM_PATH = "/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin"


def file_digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def tree_digest(directory: Path) -> str:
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


def check_digest(path: Path, expected: str) -> None:
    actual = tree_digest(path) if path.is_dir() else file_digest(path)
    if actual != expected:
        raise ValueError(f"SHA-256 mismatch for {path}")


def verify_checks(work: Path, digest: str) -> None:
    check_digest(work / "checks", digest)


def executable(name: str | Path, expected: str) -> Path:
    candidate = shutil.which(str(name))
    if not candidate:
        raise FileNotFoundError(f"Missing tool: {name}")
    path = Path(candidate).resolve(strict=True)
    check_digest(path, expected)
    return path


def locate_rust(work: Path, cache: Path, digest: str, archives: dict[str, Archive]) -> Path:
    if shutil.which("rustc"):
        return executable("rustc", digest).parent.parent
    root = work / "rust"
    root.mkdir(mode=0o700)
    for package in ("rustc", "cargo", "rust-std"):
        file = obtain(cache, archives[package])
        folder = package + "-" + RUST_TARGET if package == "rust-std" else package
        unpack(file, root, file.name.removesuffix(".tar.xz") + "/" + folder + "/")
    return executable(root / "bin/rustc", digest).parent.parent


RustFile = Literal["rustc", "cargo", "rustdoc", "rust_llvm", "rust_driver", "rust_target", "rust_material"]


def rust_files(root: Path) -> dict[RustFile, Path]:
    return {
        "rustc": root / "bin/rustc",
        "cargo": root / "bin/cargo",
        "rustdoc": root / "bin/rustdoc",
        "rust_llvm": root / "lib/libLLVM.dylib",
        "rust_driver": next((root / "lib").glob("librustc_driver-*.dylib")),
        "rust_target": root / "lib/rustlib" / RUST_TARGET,
        "rust_material": root / "share/doc/rust/COPYRIGHT-library.html",
    }


def build_environment(work: Path, rust: Path) -> dict[str, str]:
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
    def __init__(self, pins: ToolPins, work: Path, verify: bool) -> None:
        self.pins = pins
        self.work = work
        self.check_apple()
        check_digest(Path(sys.executable).resolve(), pins["python"])
        for path, digest in pins["executables"].items():
            executable(path, digest)
        if verify:
            for path, digest in pins["test_binaries"].items():
                executable(path, digest)

    def check_apple(self) -> None:
        check_digest(SDK, self.pins["sdk"])
        check_digest(APPLE_TOOLS, self.pins["apple_tools"])
        check_digest(PLATFORM / "usr", self.pins["platform_tools"])

    def check_rust(self) -> None:
        for name, path in rust_files(self.rust).items():
            check_digest(path, self.pins[name])
        check_digest(self.checks.clippy, self.pins["clippy_driver"])
        check_digest(self.checks.clippy.with_name("cargo-clippy"), self.pins["cargo_clippy"])
        for directory in (self.work, *self.work.parents):
            if any((directory / ".cargo" / name).exists() for name in ("config", "config.toml")):
                raise ValueError(f"Unexpected enclosing Cargo configuration in {directory}")

    def check_render_tools(self) -> None:
        check_digest(self.node, self.pins["node"])
        check_digest(self.work / "magick", self.pins["magick"])

    def prepare(self, cache: Path) -> None:
        for directory in ("home", "tmp", "cargo"):
            (self.work / directory).mkdir(mode=0o700)
        pins = self.pins
        self.rust = locate_rust(self.work, cache, pins["rustc"], pins["distribution"])
        self.cargo = self.rust / "bin/cargo"
        self.env = build_environment(self.work, self.rust)
        self.checks = prepare_tools(self.work, cache, pins)
        verify_checks(self.work, pins["checks"])
        self.check_rust()
        node = install_node(obtain(cache, pins["distribution"]["node"]), self.work / "node")
        self.node = executable(node, pins["node"])
        self.magick = install_magick(obtain(cache, pins["distribution"]["magick"]), self.work / "magick")
        self.check_render_tools()
        check_version([str(self.magick), "-version"], pins["versions"]["magick"], self.env)
        for name, tool in (("rust", self.rust / "bin/rustc"), ("cargo", self.cargo), ("node", self.node)):
            check_version([str(tool), "--version"], pins["versions"][name], self.env)
        self.checks.verify_versions(self.env, pins["versions"])
        verify_checks(self.work, pins["checks"])
