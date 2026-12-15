from collections.abc import Iterable, Mapping
import json
from pathlib import Path
import tomllib

from build_types import BuildLock, ChangeSet, fields, strings, text
from engine import verify
from toolchain import Toolchain, rust_files


def compiled_materials(records: Iterable[Mapping[str, object]], packages: dict[Path, dict[str, bytes]]) -> dict[str, bytes]:
    compiled = set()
    for record in records:
        if text(record.get("reason"), "reason") != "compiler-artifact":
            continue
        if text(record.get("package_id"), "package_id").startswith("registry+"):
            compiled.add(Path(text(record.get("manifest_path"), "manifest_path")).parent)
    if not compiled:
        raise ValueError("Cargo reported no external packages")
    files = {}
    for directory in sorted(compiled):
        if not packages.get(directory):
            raise ValueError(f"Missing verified package materials for {directory.name}")
        for name, data in packages[directory].items():
            files[f"crates/{directory.name}/{name}"] = data
    return files


def change_record(lock: ChangeSet, application: str, version: str, authors: list[str]) -> bytes:
    changes = {}
    added = {}
    for name in sorted(lock["patches"]):
        result = lock["outputs"][name]
        if name in lock["inputs"]:
            changes[name] = {"original": lock["inputs"][name], "result": result}
        else:
            added[name] = result
    record = {
        "repository": lock["repository"], "commit": lock["commit"], "authors": authors,
        "modified_by": application, "version": version, "modified": changes, "added": added,
    }
    return (json.dumps(record, indent=2) + "\n").encode()


def collect(work: Path, lock: BuildLock, tools: Toolchain, records: list[dict[str, object]],
            packages: dict[Path, dict[str, bytes]], application: str, version: str) -> dict[str, bytes]:
    files = compiled_materials(records, packages)
    for name, digest in lock["materials"].items():
        path = work / "materials" / name
        files["open-svpflow/" + name] = verify(path.read_bytes(), digest, path)
    authors = set()
    for name in ("crates/svpflow1/Cargo.toml", "crates/svpflow2/Cargo.toml"):
        manifest = verify((work / "source" / name).read_bytes(), lock["inputs"][name], name)
        document: object = tomllib.loads(manifest.decode())
        package = fields(fields(document, name).get("package"), "package")
        authors.update(strings(package.get("authors"), "authors"))
    files["open-svpflow/changes.json"] = change_record(lock, application, version, sorted(authors))
    rust = rust_files(tools.rust)["rust_material"]
    files["rust/" + rust.name] = verify(rust.read_bytes(), lock["tools"]["rust_material"], rust)
    return files
