from pathlib import Path
import subprocess
import tarfile
import tomllib
from typing import NamedTuple

from build_types import BuildLock, CrateMaterials, array, fields, text
from engine import CargoTools, member_data, members, verify
from toolchain import RUST_TARGET


class LockedPackage(NamedTuple):
    name: str
    version: str
    checksum: str


def locked_packages(data: bytes) -> dict[str, LockedPackage]:
    document: object = tomllib.loads(data.decode())
    packages = fields(document, "Cargo.lock").get("package")
    locked = {}
    for value in array(packages, "package"):
        package = fields(value, "package")
        name = text(package.get("name"), "name")
        version = text(package.get("version"), "version")
        if "checksum" in package:
            locked[name + "-" + version] = LockedPackage(name, version, text(package["checksum"], "checksum"))
    return locked


def verify_package(archive: Path, directory: Path, pin: CrateMaterials) -> dict[str, bytes]:
    if archive.is_symlink() or directory.is_symlink():
        raise ValueError(f"Unexpected link for {directory.name}")
    verify(archive.read_bytes(), pin["sha256"], archive)
    files = set()
    materials = {}
    with tarfile.open(archive, mode="r:gz") as package:
        for name, item in members(package, directory.name):
            data = member_data(package, item)
            path = directory / name
            if path.is_symlink() or not path.is_file() or path.read_bytes() != data:
                raise ValueError(f"Invalid Cargo source: {name}")
            files.add(name)
            if name in pin["materials"]:
                materials[name] = verify(data, pin["materials"][name], name)
    for path in directory.rglob("*"):
        name = path.relative_to(directory).as_posix()
        if path.is_symlink() or not (path.is_dir() or name == ".cargo-ok" or name in files):
            raise ValueError(f"Unexpected Cargo file: {path}")
    if materials.keys() != pin["materials"].keys():
        raise ValueError(f"Missing package materials in {directory.name}")
    return materials


def verify_registry(tree: Path, lock: BuildLock, home: Path) -> dict[Path, dict[str, bytes]]:
    data = verify((tree / "Cargo.lock").read_bytes(), lock["inputs"]["Cargo.lock"], "Cargo.lock")
    locked = locked_packages(data)
    registry = home / "registry"
    archives = list((registry / "cache").glob("*/*.crate"))
    if len(archives) != len(lock["registry"]) or {p.stem for p in archives} != lock["registry"].keys():
        raise ValueError("Unexpected Cargo dependency set")
    result = {}
    for archive in sorted(archives):
        key = archive.stem
        package = locked[key]
        pin = lock["registry"][key]
        url = f'https://static.crates.io/crates/{package.name}/{archive.name}'
        if (pin["version"], pin["url"], pin["sha256"]) != (package.version, url, package.checksum):
            raise ValueError(f"Cargo.lock mismatch for {key}")
        directory = registry / "src" / archive.parent.name / key
        if directory.resolve() != directory or archive.resolve() != archive:
            raise ValueError(f"Unexpected registry path for {key}")
        result[directory] = verify_package(archive, directory, pin)
    return result


def fetch(tree: Path, tools: CargoTools) -> None:
    subprocess.run([tools.cargo, "fetch", "--locked", "--target", RUST_TARGET],
                   cwd=tree, env=tools.env, check=True)
