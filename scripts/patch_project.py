import hashlib
from pathlib import Path

from build_types import BuildLock
import engine


def inputs(original: Path) -> dict[str, bytes]:
    return {p.relative_to(original).as_posix(): p.read_bytes()
            for p in original.rglob("*") if p.is_file()}


def record(root: Path, lock: BuildLock, name: str, script: bytes, resolved: bytes, output: bytes) -> None:
    path = root / "patches" / (name + ".sed")
    if not script:
        path.unlink()
        del lock["patches"][name]
        del lock["resolved_patches"][name]
    else:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(script)
        lock["patches"][name] = hashlib.sha256(script).hexdigest()
        lock["resolved_patches"][name] = hashlib.sha256(resolved).hexdigest()
    lock["outputs"][name] = hashlib.sha256(output).hexdigest()


def replay(root: Path, lock: BuildLock, archive: Path, base: Path) -> tuple[Path, Path]:
    output = engine.materialize(root, lock, base, archive.parent)
    return base / "source", output
