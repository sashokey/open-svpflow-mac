import hashlib
import io
import json
from pathlib import Path
import re
import subprocess
import tarfile
import tempfile
from urllib.request import urlopen


REPOSITORY = "https://github.com/Z1xus/open-svpflow"
REFERENCE = re.compile(r"@\{([^:}]+):(\d+)(?::(\d+):(\d+))?\}")


def verify(data, expected, name):
    if hashlib.sha256(data).hexdigest() != expected:
        raise ValueError(f"SHA-256 mismatch for {name}")
    return data


def download(url):
    with urlopen(url, timeout=60) as response:
        return response.read()


def archive_bytes(lock, cache):
    commit = lock["commit"]
    if lock["repository"] != REPOSITORY or not re.fullmatch("[a-f0-9]{40}", commit):
        raise ValueError("Invalid upstream repository or commit")
    url = f"https://codeload.github.com/Z1xus/open-svpflow/tar.gz/{commit}"
    archive = lock["archive"]
    if archive["url"] != url:
        raise ValueError("Archive URL does not match the pinned commit")
    path = cache / (commit + ".tar.gz")
    if path.is_symlink():
        raise ValueError("Invalid archive cache entry")
    if path.exists():
        return verify(path.read_bytes(), archive["sha256"], path)
    data = verify(download(url), archive["sha256"], url)
    cache.mkdir(parents=True, exist_ok=True)
    with path.open("xb") as file:
        file.write(data)
    return data


def members(archive, root):
    seen = set()
    for member in archive:
        parts = member.name.split("/")
        if parts[0] != root or any(part in ("", ".", "..") for part in parts):
            raise ValueError(f"Unexpected archive path: {member.name}")
        if member.isdir():
            continue
        name = "/".join(parts[1:])
        if not member.isfile() or not name or name in seen:
            raise ValueError(f"Unexpected archive member: {member.name}")
        seen.add(name)
        yield name, member


def extract(data, lock, source):
    materials = lock.get("materials", {})
    with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as archive:
        for path, member in members(archive, "open-svpflow-" + lock["commit"]):
            if path in lock["inputs"]:
                directory, digest = source, lock["inputs"][path]
            elif path in materials:
                directory, digest = source.parent / "materials", materials[path]
            else:
                continue
            content = verify(archive.extractfile(member).read(), digest, path)
            write_new(directory / path, content)
    if materials:
        verified_tree(source.parent / "materials", materials)


def write_new(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("xb") as file:
        file.write(data)


def verified_tree(tree, entries):
    files = {}
    for path in tree.rglob("*"):
        if path.is_symlink():
            raise ValueError(f"Unexpected link: {path}")
        if path.is_dir():
            continue
        name = path.relative_to(tree).as_posix()
        if name not in entries or not path.is_file():
            raise ValueError(f"Unexpected file: {path}")
        files[name] = verify(path.read_bytes(), entries[name], path)
    if files.keys() != entries.keys():
        raise ValueError(f"Missing files: {sorted(entries.keys() - files.keys())}")
    return files


def resolve_expressions(script, sources):
    def expression(match):
        name, number, start, end = match.groups()
        if not 1 <= int(number) <= len(sources[name]):
            raise ValueError(f"Invalid expression line in {name}")
        line = sources[name][int(number) - 1]
        if start is not None and not 0 <= int(start) < int(end) <= len(line):
            raise ValueError(f"Invalid expression range in {name}")
        text = line.strip() if start is None else line[int(start):int(end)]
        return text.replace("\\", "\\\\")

    return REFERENCE.sub(expression, script.decode()).encode()


def apply_sed(script, data):
    with tempfile.NamedTemporaryFile() as file:
        file.write(script)
        file.flush()
        result = subprocess.run(
            ["/usr/bin/sed", "-E", "-f", file.name], input=data, capture_output=True,
            env={"LC_ALL": "C", "PATH": "/usr/bin:/bin"}, timeout=30
        )
        if result.returncode:
            raise ValueError(result.stderr.decode(errors="replace"))
        return result.stdout


def transform(root, lock, source, destination):
    inputs = verified_tree(source, lock["inputs"])
    scripts = verified_tree(root / "patches", {name + ".sed": sha for name, sha in lock["patches"].items()})
    sources = {path: data.decode().splitlines() for path, data in inputs.items()}
    destination.mkdir()
    for path, expected in lock["outputs"].items():
        if path in lock["patches"]:
            script = resolve_expressions(scripts[path + ".sed"], sources)
            verify(script, lock["resolved_patches"][path], path + ".sed")
            data = apply_sed(script, inputs.get(path, b"\n"))
        else:
            data = inputs[path]
        write_new(destination / path, verify(data, expected, path))


def materialize(root, lock, work, cache):
    for name in set(lock["inputs"]) | set(lock["outputs"]) | set(lock["patches"]):
        if not name or Path(name).is_absolute() or ".." in Path(name).parts:
            raise ValueError(f"Invalid manifest path: {name}")
    changed = {path for path, sha in lock["outputs"].items() if lock["inputs"].get(path) != sha}
    if (not changed or changed != set(lock["patches"]) or changed != set(lock["resolved_patches"])
            or lock["inputs"].keys() - lock["outputs"].keys()):
        raise ValueError("Inconsistent patch manifest")
    work.mkdir(parents=True, exist_ok=False)
    data = archive_bytes(lock, cache)
    source = work / "source"
    extract(data, lock, source)
    tree = work / "engine"
    transform(root, lock, source, tree)
    return tree


def cargo_environment(tree, tools):
    home = tools.env["CARGO_HOME"]
    flags = [f"--remap-path-prefix={tree}=/engine", f"--remap-path-prefix={home}=/cargo"]
    return dict(tools.env, CARGO_ENCODED_RUSTFLAGS="\x1f".join(flags), CARGO_NET_OFFLINE="true")


def compile_engine(tree, lock, target, tools):
    verified_tree(tree, lock["outputs"])
    result = subprocess.run(
        [tools.cargo, "build", "--release", "--offline", "--locked", "--message-format=json-render-diagnostics",
         "--target-dir", target, "-p", "svpflow1", "-p", "svpflow2", "-p", "svpflow-capi"],
        cwd=tree, env=cargo_environment(tree, tools), check=True, stdout=subprocess.PIPE
    )
    return [json.loads(line) for line in result.stdout.splitlines()]
