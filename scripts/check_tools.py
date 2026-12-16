from collections.abc import Callable
from dataclasses import dataclass
import hashlib
from pathlib import Path
import re
import stat
import subprocess
import sys
import tarfile
from urllib.parse import urlsplit
import zipfile

from build_types import Archive, ToolPins, json_fields
from engine import download


def cached_archive(cache: Path, url: str, digest: str, fetch: Callable[[str], bytes] = download) -> Path:
    address = urlsplit(url)
    name = Path(address.path).name
    if address.scheme != "https" or not address.hostname or not name or name == "..":
        raise ValueError(f"Invalid tool archive URL: {url}")
    cache.mkdir(parents=True, exist_ok=True)
    file = cache / name
    if file.is_symlink() or file.resolve() != file.absolute():
        raise ValueError(f"Invalid cache path: {file}")
    cached = file.exists()
    data = file.read_bytes() if cached else fetch(url)
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError(f"SHA-256 mismatch for {name}")
    if not cached:
        with file.open("xb") as stream:
            stream.write(data)
    return file


def destination(root: Path, name: str, seen: set[str]) -> Path:
    if name in seen or any(part in ("", ".", "..") for part in name.split("/")):
        raise ValueError(f"Unexpected tool archive entry: {name}")
    seen.add(name)
    path = root / name
    if path.resolve() != path.absolute():
        raise ValueError(f"Unexpected link in tool path: {path}")
    return path


def write_component(path: Path, data: bytes, mode: int) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("xb") as stream:
        stream.write(data)
    path.chmod(0o755 if mode & 0o111 else 0o644)


def unpack_wheel(file: Path, root: Path) -> None:
    seen: set[str] = set()
    with zipfile.ZipFile(file) as wheel:
        for entry in wheel.infolist():
            path = destination(root, entry.filename.removesuffix("/"), seen)
            mode = entry.external_attr >> 16
            if stat.S_IFMT(mode) not in (0, stat.S_IFREG, stat.S_IFDIR):
                raise ValueError(f"Invalid wheel member: {entry.filename}")
            if not entry.is_dir():
                write_component(path, wheel.read(entry), mode)


def unpack(file: Path, root: Path, prefix: str = "", *, members: set[str] | None = None) -> None:
    if file.suffix == ".whl":
        unpack_wheel(file, root)
        return
    seen: set[str] = set()
    with tarfile.open(file) as archive:
        for item in archive:
            destination(root, item.name, seen)
            if item.isdir():
                continue
            if not item.isfile():
                raise ValueError(f"Invalid tool archive member: {item.name}")
            if not item.name.startswith(prefix):
                continue
            name = item.name.removeprefix(prefix)
            if name == "manifest.in" or (members is not None and name not in members):
                continue
            stream = archive.extractfile(item)
            if stream is None:
                raise ValueError(f"Missing tool archive data: {name}")
            with stream:
                write_component(destination(root, name, set()), stream.read(), item.mode)


DAWN = "dist/darwin-universal/dawn.node"


def install_shader_checker(file: Path, root: Path, version: str) -> None:
    unpack(file, root, "package/", members={"package.json", DAWN})
    manifest = json_fields((root / "package.json").read_bytes())
    if manifest.get("name") != "webgpu" or manifest.get("version") != version:
        raise ValueError("Unexpected WebGPU checker version")
    if not (root / DAWN).is_file():
        raise ValueError("Missing WebGPU checker")


def install_magick(file: Path, root: Path) -> Path:
    configuration = {"colors.xml", "delegates.xml", "policy.xml"}
    files = {"bin/magick"} | {"etc/ImageMagick-7/" + name for name in configuration}
    unpack(file, root, file.name.removesuffix(".tar.xz") + "/", members=files)
    if not all((root / name).is_file() for name in files):
        raise ValueError("Incomplete ImageMagick distribution")
    return root / "bin/magick"


def install_node(file: Path, root: Path) -> Path:
    name = file.name.removesuffix(".tar.xz") + "/bin/node"
    path = root / "bin/node"
    with tarfile.open(file) as archive:
        member = archive.getmember(name)
        if not member.isfile():
            raise ValueError("Invalid Node binary")
        stream = archive.extractfile(member)
        if stream is None:
            raise ValueError("Node executable is missing")
        with stream:
            write_component(path, stream.read(), member.mode)
    return path


def check_version(command: list[str], version: str, env: dict[str, str]) -> None:
    output = subprocess.check_output(command, env=env, text=True, timeout=30, stderr=subprocess.STDOUT)
    if not re.search(r"(?<![\d.])" + re.escape(version) + r"(?![\d.])", output):
        raise ValueError(f"Unexpected version of {command[0]}: {output.strip()}")


def obtain(cache: Path, pin: Archive) -> Path:
    return cached_archive(cache, pin["url"], pin["sha256"])


@dataclass(frozen=True)
class CheckTools:
    python: Path
    clippy: Path
    lua: Path
    typescript: Path
    shellcheck: Path
    wgsl: Path

    @classmethod
    def at(cls, root: Path) -> "CheckTools":
        return cls(root / "python", root / "clippy/bin/clippy-driver", root / "lua/bin/lua-language-server",
                   root / "ts/lib/tsc", root / "shell/shellcheck", root / "wgsl" / DAWN)

    def mypy_environment(self, env: dict[str, str]) -> dict[str, str]:
        return dict(env, PYTHONPATH=str(self.python), PYTHONNOUSERSITE="1")

    def verify_versions(self, env: dict[str, str], versions: dict[str, str]) -> None:
        check_version([sys.executable, "-B", "-S", "-P", "-Werror", "-m", "mypy", "--version"],
                      versions["mypy"], self.mypy_environment(env))
        check_version([str(self.lua), "--logpath=" + env["TMPDIR"], "--version"], versions["lua-language-server"], env)
        for name, tool in (("shellcheck", self.shellcheck), ("@typescript/typescript-darwin-arm64", self.typescript)):
            check_version([str(tool), "--version"], versions[name], env)
        check_version([str(self.clippy), "--version"], versions["clippy_driver"], env)


def prepare_tools(work: Path, cache: Path, pins: ToolPins) -> CheckTools:
    root = work / "checks"
    root.mkdir(mode=0o700)
    archives = pins["distribution"]
    python = root / "python"
    for package in ("mypy", "mypy-extensions", "typing-extensions", "pathspec", "librt", "ast-serialize"):
        unpack(obtain(cache, archives[package]), python)
    clippy = obtain(cache, archives["clippy"])
    unpack(clippy, root / "clippy", clippy.name.removesuffix(".tar.xz") + "/clippy-preview/")
    unpack(obtain(cache, archives["lua-language-server"]), root / "lua")
    unpack(obtain(cache, archives["shellcheck"]), root / "shell", "shellcheck-v" + pins["versions"]["shellcheck"] + "/")
    unpack(obtain(cache, archives["@typescript/typescript-darwin-arm64"]), root / "ts", "package/")
    modules = root / "ts/node_modules"
    unpack(obtain(cache, archives["@types/node"]), modules / "@types/node", "node/")
    unpack(obtain(cache, archives["undici-types"]), modules / "undici-types", "package/")
    install_shader_checker(obtain(cache, archives["webgpu"]), root / "wgsl", pins["versions"]["webgpu"])
    return CheckTools.at(root)
