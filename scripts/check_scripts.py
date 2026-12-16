from collections import Counter
from dataclasses import dataclass
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile
from typing import override

from build_types import fields, json_fields
from check_rust import line_mapping
from check_tools import CheckTools


CONFIG = Path(__file__).resolve().parents[1] / "checks/webgpu/tsconfig.json"
CONFIG_DIGEST = "0db41d634b8d05831a838eb528718dfa2801566affebe2442661f290a1805141"
MODULE = "crates/svpflow-wasm/webgpu.js"
SCRIPT_TYPES = {".js", ".cjs", ".mjs", ".ts", ".cts", ".mts"}
DIAGNOSTIC = re.compile(r"^(.+)\((\d+),(\d+)\): error (TS\d+): (.+)$")


@dataclass(frozen=True)
class Finding:
    file: str
    line: int
    column: int
    code: str
    message: str

    @override
    def __str__(self) -> str:
        return f"{self.file}:{self.line}:{self.column}: {self.code} {self.message}"


def typescript(tsc: Path, root: Path, files: list[Path]) -> list[Finding]:
    if hashlib.sha256(CONFIG.read_bytes()).hexdigest() != CONFIG_DIGEST:
        raise ValueError("Unexpected TypeScript configuration")
    options = fields(json_fields(CONFIG.read_bytes())["compilerOptions"], "compiler options")
    options["typeRoots"] = [str(tsc.parents[1] / "node_modules/@types")]
    options["rootDir"] = str(root)
    config = {"compilerOptions": options, "files": [str(path) for path in files]}
    with tempfile.TemporaryDirectory() as temporary:
        project = Path(temporary) / "tsconfig.json"
        project.write_text(json.dumps(config))
        result = subprocess.run([tsc, "--project", project], cwd=root, text=True,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120)
    findings = []
    for line in result.stdout.splitlines():
        match = DIAGNOSTIC.fullmatch(line)
        if match:
            name, number, column, code, detail = match.groups()
            findings.append(Finding(name, int(number), int(column), code, detail))
        elif line and not line.startswith(" "):
            raise ValueError(line)
    if result.returncode not in (0, 1, 2) or (result.returncode == 0) != (not findings):
        raise ValueError(f"Unexpected TypeScript result: {result.returncode} {result.stdout}")
    return findings


def check_shell(path: Path, checker: Path) -> None:
    if re.search(r"#\s*shellcheck\b", path.read_text()):
        raise ValueError(f"{path}: shellcheck directives forbidden")
    if not checker.is_file():
        raise ValueError(f"{path}: missing shellcheck")
    subprocess.run(["/bin/bash", "-n", path], check=True, timeout=30)
    result = subprocess.run([checker, "--norc", "--enable=all", "--severity=style", "--format=gcc", path],
                            capture_output=True, text=True, timeout=30)
    if result.returncode or result.stdout or result.stderr:
        raise ValueError(f"{path}: {result.stdout}{result.stderr}")


def check_source(path: Path, code: str) -> None:
    if re.search(r"\bany\b|@ts-(?:ignore|nocheck|expect-error)|\bas\s+(?!const\b)\w+", code):
        raise ValueError(f"{path}: type erasure or suppression forbidden")
    for boundary in re.finditer(r"\b(?:JSON\s*\.\s*parse|require|createRequire|import)\s*\(", code):
        prefix = code[:boundary.start()]
        if not re.search(r":\s*unknown\s*=\s*(?:await\s+)?$", prefix):
            raise ValueError(f"{path}: unchecked dynamic value forbidden")


def check_owned(root: Path, tools: CheckTools) -> None:
    files = []
    for path in sorted(root.rglob("*")):
        if path.relative_to(root).parts[0] in (".git", ".superpowers"):
            continue
        if path.suffix not in SCRIPT_TYPES | {".command", ".sh"}:
            continue
        if not path.is_file() or path.resolve() != path:
            raise ValueError(f"Invalid source path: {path}")
        if path.suffix in SCRIPT_TYPES:
            check_source(path, path.read_text())
            files.append(path)
        else:
            check_shell(path, tools.shellcheck)
    if files:
        findings = typescript(tools.typescript, root, files)
        if findings:
            raise ValueError("\n".join(map(str, findings)))


PARAMETERS = {
    "constructor": "device:GPUDevice config:RendererConfig",
    "uploadSources": "source0:unknown source1:unknown",
    "finishBatch": "weights:Float32Array bright:boolean grading:Grading",
    "#texture": "width:number height:number format:GPUTextureFormat usage:number",
    "uploadSource": "k:number frame:unknown",
    "#linearLuma": "source:StoredFrame",
    "forgetBefore": "k:number",
    "encode": "smoother:MotionPlan frame:number encoder:GPUCommandEncoder",
}


def checked_module(source: str) -> str:
    lines = []
    for line in source.splitlines():
        method = re.match(r"^  (?:async )?(#?\w+)\(", line)
        prefix = ""
        method_name: str = method.group(1) if method else ""
        if method_name in PARAMETERS:
            spec = PARAMETERS[method_name]
            if method_name == "constructor" and "code," in line:
                spec = "device:GPUDevice code:string size:FrameSize"
            tags = []
            for entry in spec.split():
                name, kind = entry.split(":")
                tags.append(f"@param {{{kind}}} {name}")
            prefix = "/** " + " ".join(tags) + " */ "
        elif re.match(r"^const packed\s*=", line):
            prefix = "/** @param {ArrayBufferView} view */ "
        elif re.match(r"^\s*this\.sources\s*=", line):
            prefix = "/** @type {Map<number, StoredFrame>} */ "
        elif re.match(r"^\s*this\.gradingKey\s*=", line):
            prefix = "/** @type {string|null} */ "
        lines.append(prefix + line)
    return "\n".join(lines) + "\n"


def patch_findings(tsc: Path, data: bytes) -> list[Finding]:
    with tempfile.TemporaryDirectory() as folder:
        root = Path(folder).resolve()
        source = root / "webgpu.mjs"
        source.write_text(checked_module(data.decode()))
        declarations = root / "api.d.ts"
        declarations.write_bytes(CONFIG.with_name("api.d.ts").read_bytes())
        return typescript(tsc, root, [source, declarations])


def check_webgpu(source: Path, tree: Path, tsc: Path) -> None:
    before = (source / MODULE).read_bytes()
    after = (tree / MODULE).read_bytes()
    mapping = line_mapping(before, after)
    for number, line in enumerate(after.decode().splitlines(), 1):
        if number not in mapping:
            check_source(tree / MODULE, line)
    baseline = Counter(patch_findings(tsc, before))
    problems = []
    for issue in patch_findings(tsc, after):
        original = Finding(issue.file, mapping.get(issue.line, 0), issue.column, issue.code, issue.message)
        if baseline[original]:
            baseline[original] -= 1
        else:
            problems.append(issue)
    if problems:
        raise ValueError("\n".join(map(str, problems)))
    print("WebGPU patch has no new TypeScript diagnostics")


def check_scripts(root: Path, tree: Path, tools: CheckTools) -> None:
    check_owned(root, tools)
    check_webgpu(tree.parent / "source", tree, tools.typescript)


if __name__ == "__main__":
    check_owned(Path(sys.argv[1]).resolve(), CheckTools.at(Path(sys.argv[2]).resolve()))
