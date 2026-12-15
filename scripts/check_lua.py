from pathlib import Path
import hashlib
import os
import re
import subprocess
import sys
import tempfile
from urllib.parse import unquote, urlsplit

from build_types import array, fields, json_fields, text
from check_tools import CheckTools


DEFINITIONS = Path(__file__).resolve().parents[1] / "checks/lua"
CONFIG = DEFINITIONS / ".luarc.json"
CONFIG_DIGEST = "ee95370a27b160a30e95550e957a85e0ebf3dafcb1933d20ba8d84d62e32d2dc"
PROBE = "print(__svp_coverage)\n"


OBSERVE = re.compile(
    r"""(?m)^[ \t]*mp\.observe_property\(\s*["']([^"']+)["'],\s*["'](\w+)["'],\s*(\w+)\s*\)"""
)


def observer_calls(code: str) -> str:
    local_function = re.compile(r"local\s+function\s+(\w+)\s*\(\s*\w+\s*,")
    handlers = {item.group(1) for item in local_function.finditer(code)}
    payloads = {"bool": "true", "number": "1.5", "string": "'value'", "vf": "{{name='lavfi'}}",
                "dropped-files": "{time=1, files={'sample.mov'}}", "osd-dimensions": "{w=640,h=480}"}

    def exercise(match: re.Match[str]) -> str:
        name: str = match.group(1)
        kind: str = match.group(2)
        callback: str = match.group(3)
        if callback not in handlers:
            return match.group()
        payload_key = name if kind == "native" else kind
        payload = payloads[payload_key]
        return f"{match.group()}; {callback}('{name}', {payload})"

    return OBSERVE.sub(exercise, code)


def staged_sources(root: Path, workspace: Path) -> dict[str, str]:
    sources = {}
    for base in (DEFINITIONS, root):
        for path in sorted(base.rglob("*.lua")):
            relative = path.relative_to(base)
            if base == root and (relative.parts[0] in (".git", ".superpowers") or path.is_relative_to(DEFINITIONS)):
                continue
            if path.resolve() != path or not path.is_file():
                raise ValueError(f"Invalid Lua file: {relative}")
            code = path.read_text()
            if re.search(r"--+\s*@(?:diagnostic|cast|as|meta)\b|--+\s*@.*\b(?:any|unknown)\b", code):
                raise ValueError(f"Lua type escape forbidden in {relative}")
            target = workspace / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            with target.open("x") as output:
                output.write(PROBE + observer_calls(code))
            sources[relative.as_posix()] = code
    return sources


def verify_report(report: Path, sources: set[str]) -> None:
    if not report.is_file():
        raise ValueError("LuaLS report missing")
    results = json_fields(report.read_bytes())
    workspace = report.parent / "sources"
    issues = []
    covered: set[str] = set()
    for uri, entries in results.items():
        path = Path(unquote(urlsplit(uri).path)).relative_to(workspace).as_posix()
        markers = set()
        for item in array(entries, "diagnostics"):
            entry = fields(item, "diagnostic")
            code = text(entry.get("code"), "code")
            start = fields(fields(entry.get("range"), "range").get("start"), "start")
            line = start.get("line")
            if type(line) is not int:
                raise ValueError(f"Invalid diagnostic position for {path}")
            if line == 0 and code in ("undefined-global", "no-unknown"):
                markers.add(code)
            else:
                message = text(entry.get("message"), "message").splitlines()[0]
                issues.append(f"{path}:{line}: {code}: {message}")
        if markers == {"undefined-global", "no-unknown"}:
            covered.add(path)
    if sources != covered:
        raise ValueError(f"Incomplete LuaLS coverage: {sorted(sources ^ covered)}")
    if issues:
        raise ValueError("\n".join(sorted(issues)))


def analyze(root: Path, lua: Path) -> None:
    if hashlib.sha256(CONFIG.read_bytes()).hexdigest() != CONFIG_DIGEST:
        raise ValueError("Unexpected LuaLS configuration")
    with tempfile.TemporaryDirectory() as directory:
        work = Path(directory).resolve()
        workspace = work / "sources"
        sources = staged_sources(root, workspace)
        report = work / "result.json"
        command = [str(lua), "--check=" + str(workspace), "--logpath=" + str(work / "logs"),
                   "--metapath=" + str(work / "meta"), "--configpath=" + str(CONFIG),
                   "--checklevel=Warning", "--check_format=json", "--check_out_path=" + str(report)]
        env = {"PATH": os.defpath, "HOME": str(work), "TMPDIR": str(work)}
        result = subprocess.run(command, cwd=work, env=env, timeout=90, capture_output=True, text=True)
        if result.returncode != 1:
            raise ValueError(f"LuaLS coverage probe failed: {result.stdout} {result.stderr}")
        verify_report(report, set(sources))
        for source, code in sources.items():
            (workspace / source).write_text(code)
        result = subprocess.run(command, cwd=work, env=env, timeout=90, capture_output=True, text=True)
        if result.returncode or report.read_bytes().strip() not in (b"{}", b"[]"):
            raise ValueError(f"LuaLS failed: {result.stdout} {result.stderr}")
        print(f"LuaLS verified {len(sources)} sources including API declarations")


def check_lua(root: Path, tools: CheckTools) -> None:
    analyze(root, tools.lua)


if __name__ == "__main__":
    analyze(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve())
