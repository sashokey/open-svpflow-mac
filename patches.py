from __future__ import annotations

import argparse
import difflib
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
from typing import TYPE_CHECKING, Protocol

if TYPE_CHECKING:
    from build_types import BuildLock, Editor


sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parent
LOCK = "dependencies.lock"
STEPS = {
    "prepare": "Download the pinned engine and apply the project patches outside Git.",
    "status": "Show the revision, edit directory and pending changes without downloading.",
    "diff": "Show your source edits. Use --upstream for all differences from upstream.",
    "generate": "Rebuild changed patches and hashes after a clean replay. Review the diff first.",
    "verify": "Reapply locked patches and compare with your source tree byte for byte.",
}


class Options(argparse.Namespace):
    command: str = ""
    work: Path | None
    cache: Path | None
    upstream: bool


class PatchProject(Protocol):
    def inputs(self, original: Path) -> dict[str, bytes]: ...

    def record(self, root: Path, lock: BuildLock, name: str, script: bytes, resolved: bytes, output: bytes) -> None: ...

    def replay(self, root: Path, lock: BuildLock, archive: Path, base: Path) -> tuple[Path, Path]: ...


def options() -> Options:
    parser = argparse.ArgumentParser(
        description="Edit OpenSVPFlow sources without editing sed by hand.",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="\n".join(f"  {name:10} {help_text}" for name, help_text in STEPS.items()) +
        "\n\n  python3 patches.py prepare\n"
        "  Edit the source files in the printed engine directory.\n"
        "  python3 patches.py diff\n  python3 patches.py generate\n"
        "  python3 patches.py verify\n"
        "  Review patches and dependencies.lock in Git. Keep the workspace private.\n"
        "  For another workspace specify a new --work path on every command.\n"
        "  Keep generated build artifacts outside engine/. Never edit .sed files by hand.\n"
        "  Source matching detects copied lines. Review shorter and rewritten fragments yourself.")
    parser.add_argument("command", choices=STEPS, nargs="?")
    parser.add_argument("--work", type=Path, help="external workspace, unique per checkout by default")
    parser.add_argument("--cache", type=Path, help="external cache of <commit>.tar.gz")
    parser.add_argument("--upstream", action="store_true", help="compare against the unmodified engine")
    args = parser.parse_args(namespace=Options())
    if not args.command:
        parser.print_help()
        parser.exit()
    if args.upstream and args.command != "diff":
        parser.error("--upstream requires diff")
    return args


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def require(condition: bool, reason: str) -> None:
    if not condition:
        raise ValueError(reason)


def external(path: Path) -> Path:
    require(not path.is_symlink(), f"Unexpected link: {path}")
    path = path.absolute().resolve()
    for parent in (path, *path.parents):
        if parent.exists() and parent.samefile(ROOT):
            raise ValueError("Choose a directory outside the checkout")
    return path


def sources(tree: Path) -> dict[str, bytes]:
    require(tree.is_dir() and not tree.is_symlink(), f"Invalid source tree: {tree}")
    files = {}
    for path in sorted(tree.rglob("*")):
        require(not path.is_symlink(), f"Unexpected link: {path}")
        if path.is_dir() or path.name == ".DS_Store":
            continue
        require(path.is_file(), f"Unexpected path: {path}")
        files[path.relative_to(tree).as_posix()] = path.read_bytes()
    return files


def changes(before: dict[str, bytes], after: dict[str, bytes]) -> list[str]:
    return sorted(k for k in before.keys() | after.keys() if before.get(k) != after.get(k))


def show_diff(before: dict[str, bytes], after: dict[str, bytes]) -> None:
    for name in changes(before, after):
        old = before.get(name, b"").decode().splitlines(keepends=True)
        new = after.get(name, b"").decode().splitlines(keepends=True)
        sys.stdout.writelines(difflib.unified_diff(old, new, "a/" + name, "b/" + name))


def get_archive(lock: BuildLock, cache: Path, command: str) -> Path:
    commit = lock["editor"]["commit"]
    pin = lock["archive"]
    require(re.fullmatch("[a-f0-9]{40}", commit) is not None and lock["commit"] == commit,
            "Invalid pinned revision")
    url = "https://codeload.github.com/Z1xus/open-svpflow/tar.gz/" + commit
    require(pin["url"] == url, "Archive and revision differ")
    path = cache / (commit + ".tar.gz")
    require(not path.is_symlink(), f"Unexpected link: {path}")
    if not path.exists():
        require(command in ("prepare", "verify"), f"Missing cached archive: {path}")
        from engine import download
        data = download(url)
        require(digest(data) == pin["sha256"], "Download SHA-256 mismatch")
        cache.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=cache) as temp:
            part = Path(temp) / "download"
            part.write_bytes(data)
            os.link(part, path)
    require(path.is_file() and digest(path.read_bytes()) == pin["sha256"], "Cache SHA-256 mismatch")
    return path


def check_literals(inputs: dict[str, bytes], scripts: dict[str, bytes]) -> None:
    upstream = set()
    for data in inputs.values():
        for line in data.splitlines():
            compact = b"".join(line.split())
            if len(compact) >= 24:
                upstream.add(compact)
    for name, script in scripts.items():
        for number, line in enumerate(script.splitlines(), 1):
            literal = b"".join(line.rstrip(b"\\").split()).replace(b"\\\\", b"\\")
            require(literal not in upstream, f"Copied source line in {name} at {number}")


def prepare(work: Path, tree: Path, fingerprint: str) -> None:
    require(not work.exists(), f"Workspace exists: {work}. Use status or a different --work.")
    work.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=work.parent) as temp:
        draft = Path(temp) / "workspace"
        draft.mkdir(mode=0o700)
        shutil.copytree(tree, draft / "engine")
        (draft / "state").write_text(fingerprint)
        draft.rename(work)
    print("Edit:", work / "engine")


REFERENCE = re.compile(r"@\{([^:}]+):(\d+)(?::(\d+):(\d+))?\}")


def expand(script: bytes, inputs: dict[str, bytes]) -> bytes:
    lines = {k: v.decode().splitlines() for k, v in inputs.items()}

    def resolve(match: re.Match[str]) -> str:
        name, number, start, end = match.groups()
        require(name in lines and 1 <= int(number) <= len(lines[name]), "Invalid source line")
        raw = lines[name][int(number) - 1]
        if start is None:
            value = raw.strip()
        else:
            require(0 <= int(start) < int(end) <= len(raw), "Invalid source range")
            value = raw[int(start):int(end)]
        return value.replace("\\", "\\\\")

    return REFERENCE.sub(resolve, script.decode()).encode()


class References:
    def __init__(self, inputs: dict[str, bytes]) -> None:
        self.rows: dict[str, tuple[str, int]] = {}
        self.samples: dict[str, list[tuple[tuple[str, int], str, int]]] = {}
        for path, data in sorted(inputs.items()):
            for line, text in enumerate(data.decode().splitlines(), 1):
                key = (path, line)
                self.rows.setdefault(text.strip(), key)
                for pos in range(0, len(text) - 7, 8):
                    sample = text[pos:pos + 8]
                    if sample.strip():
                        self.samples.setdefault(sample, []).append((key, text, pos))

    def longest(self, text: str) -> tuple[int, int, str]:
        best = (0, 0, "")
        for i in range(len(text) - 7):
            for (name, line), raw, pos in self.samples.get(text[i:i + 8], ()):
                if min(i, pos) + min(len(raw) - pos, len(text) - i) <= best[0]:
                    continue
                left, right = 0, 8
                while left < min(i, pos) and text[i - left - 1] == raw[pos - left - 1]:
                    left += 1
                while right < min(len(raw) - pos, len(text) - i) and text[i + right] == raw[pos + right]:
                    right += 1
                size = left + right
                if size > best[0] and len(text[i - left:i + right].strip()) >= 8:
                    ref = f"@{{{name}:{line}:{pos - left}:{pos + right}}}"
                    best = (size, i - left, ref)
                    if size == len(text):
                        return best
        return best

    def encode(self, text: str) -> str:
        plain = text.strip()
        if len(plain) >= 4 and plain in self.rows:
            name, number = self.rows[plain]
            return text.replace(plain, f"@{{{name}:{number}}}", 1)
        size, start, ref = self.longest(text)
        if size < 12:
            return text.replace("\\", "\\\\")
        return self.encode(text[:start]) + ref + self.encode(text[start + size:])


def make_patch(before: bytes | None, after: bytes, refs: References) -> bytes:
    require(bool(after) and after.endswith(b"\n") and b"\r" not in after and b"\0" not in after,
            "Expected nonempty UTF-8 source with LF and final newline")
    require(b"@{" not in after, "Reserved patch expression in edited source")
    old = (before or b"\n").decode().split("\n")[:-1]
    new = after.decode().split("\n")[:-1]
    result = []
    for tag, start, stop, first, last in difflib.SequenceMatcher(None, old, new, autojunk=False).get_opcodes():
        if tag == "equal":
            continue
        if first < last:
            address = f"{start + 1}i" if start < len(old) else "$a"
            block = "\\\n".join(refs.encode(line) for line in new[first:last])
            result.append(address + "\\\n" + block + "\n")
        if start < stop:
            address = str(stop) if start + 1 == stop else f"{start + 1},{stop}"
            result.append(address + "d\n")
    return "".join(result).encode()


def ignore_bytecode(folder: str, names: list[str]) -> set[str]:
    return {"__pycache__"}.intersection(names)


def stage(root: Path, folder: Path, config: Editor) -> None:
    folder.mkdir()
    for name in config["support"]:
        require(name in ("scripts", "opensvpflow", "patches"), f"Unexpected support folder: {name}")
        src = root / name
        require(not src.is_symlink() and src.is_dir(), f"Invalid directory: {src}")
        for path in src.rglob("*"):
            require(not path.is_symlink(), f"Unexpected link: {path}")
        shutil.copytree(src, folder / name, ignore=ignore_bytecode)
    shutil.copyfile(root / "patches.py", folder / "patches.py")


def publish(path: Path, data: bytes | None) -> None:
    if data is None:
        path.unlink()
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=path.parent) as temp:
        part = Path(temp) / "new"
        part.write_bytes(data)
        part.replace(path)


def save(updates: dict[Path, bytes | None]) -> None:
    backups = {}
    try:
        for path, data in updates.items():
            require(not path.is_symlink(), f"Unexpected link: {path}")
            backups[path] = path.read_bytes() if path.exists() else None
            publish(path, data)
    except BaseException:
        for path, previous in reversed(list(backups.items())):
            if previous is not None or path.exists():
                publish(path, previous)
        raise


def generate(project: PatchProject, work: Path, snapshot: tuple[bytes, dict[str, bytes]], archive: Path,
             base: Path, original: Path, after: dict[str, bytes], pending: list[str]) -> None:
    from build_types import editor_lock, json_fields

    if not pending:
        print("No changes.")
        return
    start, current = snapshot
    document = json_fields(start)
    lock = editor_lock(document)
    config = lock["editor"]
    draft = base / "candidate"
    stage(ROOT, draft, config)
    require(sources(draft / "patches") == current, "Patch files changed during generation")
    stock = project.inputs(original)
    refs = References(stock)
    for name in pending:
        require(name in after, f"Missing source file: {name}")
        require(name.startswith("crates/") and name.endswith((".rs", ".js")) and
                re.fullmatch(r"[a-zA-Z0-9_./-]+", name) is not None, f"Unsupported edit: {name}")
        script = make_patch(stock.get(name), after[name], refs)
        project.record(draft, lock, name, script, expand(script, stock), after[name])
    document.update(patches=lock["patches"], resolved_patches=lock["resolved_patches"], outputs=lock["outputs"])
    updated = (json.dumps(document, indent=2, ensure_ascii=False) + "\n").encode()
    (draft / LOCK).write_bytes(updated)
    check_literals(stock, sources(draft / "patches"))
    _, replayed = project.replay(draft, lock, archive, base / "replay")
    mismatch = changes(sources(replayed), after)
    require(not mismatch, f"Replay mismatch: {mismatch}")
    require((ROOT / LOCK).read_bytes() == start and sources(work / "engine") == after,
            "Inputs changed during generation")
    require(sources(ROOT / "patches") == current, "Patch files changed during generation")
    proposed = sources(draft / "patches")
    updates = {ROOT / "patches" / k: proposed.get(k) for k in changes(current, proposed)}
    updates[ROOT / LOCK] = updated
    updates[work / "state"] = digest(updated).encode()
    save(updates)
    print("Verified and saved:", *pending, sep="\n")


def main() -> None:
    args = options()
    base = Path.home() / ".cache" / "opensvpflow-patches"
    work = external(args.work or base / digest(os.fsencode(ROOT))[:16])
    cache = external(args.cache or base / "downloads")
    require(cache != work and work not in cache.parents, "Choose a cache outside the workspace")
    sys.path.insert(0, str(ROOT / "scripts"))
    from build_types import editor_lock, json_fields
    data = (ROOT / LOCK).read_bytes()
    lock = editor_lock(json_fields(data))
    config = lock["editor"]
    fingerprint = digest(data)
    if args.command in ("status", "prepare"):
        print(config["project"], config["commit"])
        if "editable" in config:
            print("Editable files:", *config["editable"], sep="\n")
        else:
            print("Edit .rs and .js files under crates/ in the engine directory.")
    if args.command == "status":
        print("Edit:", work / "engine")
        if not work.exists():
            print("Run python3 patches.py prepare")
            return
    if work.exists():
        require(args.command != "prepare", "Workspace already exists. Use status or another --work.")
        state = work / "state"
        require(not state.is_symlink() and state.is_file() and state.read_text() == fingerprint,
                "Workspace does not match dependencies.lock. Preserve edits and prepare a new --work.")
    else:
        require(args.command in ("prepare", "verify"), "Run python3 patches.py prepare first")
    snapshot = data, sources(ROOT / "patches")
    archive = get_archive(lock, cache, args.command)
    import patch_project
    with tempfile.TemporaryDirectory() as temp:
        base = Path(temp)
        original, engine = patch_project.replay(ROOT, lock, archive, base / "baseline")
        check_literals(patch_project.inputs(original), snapshot[1])
        if args.command == "prepare":
            prepare(work, engine, fingerprint)
            return
        before = sources(engine)
        after = sources(work / "engine") if work.exists() else before
        pending = changes(before, after)
        if args.command == "status":
            print("Changed:\n" + "\n".join(pending) if pending else "Clean")
        elif args.command == "diff":
            show_diff(sources(original) if args.upstream else before, after)
        elif args.command == "verify":
            require(not pending, "Unrecorded edits: " + ", ".join(pending))
            print(f"Verified {len(before)} files at {config['commit']}")
        elif args.command == "generate":
            generate(patch_project, work, snapshot, archive, base, original, after, pending)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, KeyError, TypeError, OSError, tarfile.TarError, subprocess.SubprocessError) as error:
        sys.exit(f"patches.py: {error}")
