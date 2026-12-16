from __future__ import annotations

from collections.abc import Mapping, Sequence
import json
from pathlib import Path
from typing import TypedDict


class Archive(TypedDict):
    url: str
    sha256: str


class ToolPins(TypedDict):
    distribution: dict[str, Archive]
    versions: dict[str, str]
    executables: dict[str, str]
    test_binaries: dict[str, str]
    python: str
    node: str
    magick: str
    rustc: str
    cargo: str
    rustdoc: str
    rust_llvm: str
    rust_driver: str
    rust_target: str
    rust_material: str
    sdk: str
    apple_tools: str
    platform_tools: str
    clippy_driver: str
    cargo_clippy: str
    checks: str


class CrateMaterials(TypedDict):
    sha256: str
    materials: dict[str, str]


class CratePin(CrateMaterials):
    version: str
    url: str


class EditorOptions(TypedDict, total=False):
    editable: list[str]


class Editor(EditorOptions):
    project: str
    commit: str
    support: list[str]


class SourceInputs(TypedDict):
    commit: str
    inputs: dict[str, str]
    materials: dict[str, str]


class ChangeSet(TypedDict):
    repository: str
    commit: str
    inputs: dict[str, str]
    patches: dict[str, str]
    outputs: dict[str, str]


class EngineLock(ChangeSet):
    archive: Archive
    materials: dict[str, str]
    resolved_patches: dict[str, str]


class BuildLock(EngineLock):
    editor: Editor
    tools: ToolPins
    registry: dict[str, CratePin]


def text(value: object, name: str) -> str:
    if not isinstance(value, str):
        raise ValueError(f"Expected a string for {name}")
    return value


def fields(value: object, name: str) -> dict[str, object]:
    if not isinstance(value, dict):
        raise ValueError(f"Expected a table for {name}")
    entries: Mapping[object, object] = value
    return {text(key, name): item for key, item in entries.items()}


def array(value: object, name: str) -> Sequence[object]:
    if not isinstance(value, list):
        raise ValueError(f"Expected a list for {name}")
    items: Sequence[object] = value
    return items


def strings(value: object, name: str) -> list[str]:
    return [text(item, name) for item in array(value, name)]


def string_map(value: object, name: str) -> dict[str, str]:
    return {key: text(item, key) for key, item in fields(value, name).items()}


def json_fields(data: bytes | str) -> dict[str, object]:
    value: object = json.loads(data)
    return fields(value, "JSON")


def parse_archive(value: object) -> Archive:
    pin = fields(value, "archive")
    return Archive(url=text(pin.get("url"), "url"), sha256=text(pin.get("sha256"), "sha256"))


def parse_crate(value: object) -> CratePin:
    pin = fields(value, "crate")
    return CratePin(version=text(pin.get("version"), "version"), **parse_archive(pin),
                    materials=string_map(pin.get("materials"), "materials"))


def parse_editor(value: object) -> Editor:
    config = fields(value, "editor")
    editor = Editor(project=text(config.get("project"), "project"), commit=text(config.get("commit"), "commit"),
                    support=strings(config.get("support"), "support"))
    if "editable" in config:
        editor["editable"] = strings(config["editable"], "editable")
    return editor


def parse_tools(value: object) -> ToolPins:
    pins = fields(value, "tools")
    archives = fields(pins.get("distribution"), "distribution")

    def digest(key: str) -> str:
        return text(pins.get(key), key)

    return ToolPins(
        versions=string_map(pins.get("versions"), "versions"),
        distribution={name: parse_archive(pin) for name, pin in archives.items()},
        python=digest("python"), node=digest("node"), magick=digest("magick"),
        executables=string_map(pins.get("executables"), "executables"),
        test_binaries=string_map(pins.get("test_binaries"), "test_binaries"),
        rustc=digest("rustc"), cargo=digest("cargo"), rustdoc=digest("rustdoc"), rust_llvm=digest("rust_llvm"),
        rust_driver=digest("rust_driver"), rust_target=digest("rust_target"), rust_material=digest("rust_material"),
        sdk=digest("sdk"), platform_tools=digest("platform_tools"), apple_tools=digest("apple_tools"),
        cargo_clippy=digest("cargo_clippy"), clippy_driver=digest("clippy_driver"), checks=digest("checks"),
    )


def editor_lock(document: dict[str, object]) -> BuildLock:
    lock = document.copy()
    if "commit" not in lock:
        lock["commit"] = fields(lock.get("editor"), "editor").get("commit")
    if "archive" not in lock:
        lock["archive"] = fields(lock.get("archives"), "archives").get("osvp")
    return build_lock(lock)


def build_lock(lock: dict[str, object]) -> BuildLock:
    registry = fields(lock.get("registry"), "registry")
    return BuildLock(
        editor=parse_editor(lock.get("editor")), repository=text(lock.get("repository"), "repository"),
        commit=text(lock.get("commit"), "commit"), archive=parse_archive(lock.get("archive")),
        inputs=string_map(lock.get("inputs"), "inputs"), patches=string_map(lock.get("patches"), "patches"),
        outputs=string_map(lock.get("outputs"), "outputs"),
        resolved_patches=string_map(lock.get("resolved_patches"), "resolved_patches"),
        materials=string_map(lock.get("materials"), "materials"), tools=parse_tools(lock.get("tools")),
        registry={name: parse_crate(pin) for name, pin in registry.items()},
    )


def parse_lock(data: bytes | str) -> BuildLock:
    return build_lock(json_fields(data))


def read_lock(path: Path) -> BuildLock:
    return parse_lock(path.read_bytes())
