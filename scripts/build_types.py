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
