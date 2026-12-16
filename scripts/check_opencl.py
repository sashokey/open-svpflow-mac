from collections import Counter
import hashlib
import os
from pathlib import Path
import re
import subprocess
import sys

from check_rust import Diagnostic, Location, new_diagnostics, unchanged_lines
from toolchain import APPLE_TOOLS


CLANG = APPLE_TOOLS / "bin/clang"
FLAGS = (
    "--no-default-config", "-fsyntax-only", "-x", "cl", "-cl-std=CL1.2", "--target=spir64",
    "-fno-color-diagnostics", "-fno-caret-diagnostics", "-fmacro-backtrace-limit=0",
    "-Wall", "-Wextra", "-Wpedantic", "-Wconversion", "-Wsign-conversion", "-Wshadow",
    "-Wbad-function-cast", "-Wcast-align", "-Wcast-qual", "-Wcomma", "-Wconditional-uninitialized",
    "-Wdouble-promotion", "-Wfloat-equal", "-Wformat=2", "-Wimplicit-fallthrough",
    "-Wmissing-prototypes", "-Wmissing-variable-declarations", "-Wnull-dereference",
    "-Wpointer-arith", "-Wshorten-64-to-32", "-Wstrict-prototypes", "-Wundef",
    "-Wunreachable-code-aggressive", "-Wunsafe-buffer-usage", "-Wvla", "-Warray-bounds-pointer-arithmetic",
)
ANALYSIS = "crates/svpflow1/src/analyse/gpu.rs"
RENDER = "crates/svpflow2/src/gpu.rs"
VARIANTS = {
    (ANALYSIS, "COMPACT"): (
        "W=4 H=4 RECORD=12 S=1 SATD=0",
        "W=4 H=4 RECORD=12 S=0 SATD=0 DEV STRIDE_SAD EARLY_EXIT",
        "W=4 H=4 RECORD=12 S=1 SATD=1",
        "W=4 H=4 RECORD=12 S=1 SATD=1 SAD_GATED_SATD DEV EARLY_EXIT NO_CHROMA",
    ),
    (ANALYSIS, "KERNEL"): (
        "W=8 H=8 RECORD=12 S=1 SATD=0",
        "W=16 H=8 RECORD=12 S=1 SATD=1",
        "W=16 H=16 RECORD=12 S=0 SATD=1 NO_CHROMA",
    ),
    (RENDER, "KERNEL_SRC"): (
        "", "CUBIC CUBIC_FIELD_16", "CUBIC CUBIC_REF DITHER",
        "UV_PAIR LINEAR_LUMA=0", "UV_PAIR LINEAR_LUMA=0 CUBIC CUBIC_REF DITHER",
        "UV_PAIR LINEAR_LUMA=0 CUBIC CUBIC_FIELD_16 CUBIC_REF DITHER",
        "BLEND", "BLEND DEPTH=10", "BLEND DEPTH=16 CUBIC", "BLEND DEPTH=10 FUSE ADAPTIVE",
        "BLEND CUBIC FAST_OCC", "BLEND FUSE ADAPTIVE", "BLEND FAST_BLEND=2",
        "FAST_GPU", "FAST_GPU CUBIC FAST_OCC CUBIC_REF",
        "STILL LAYER", "HOLD CUBIC", "DEPTH=10", "DEPTH=16 CUBIC HAS_SAD",
        "ALGO=1", "ALGO=2", "ALGO=11", "ALGO=13", "ALGO=21", "ALGO=22",
    ),
}
RAW_STRING = re.compile(rb'\bconst\s+(\w+)\s*:\s*&str\s*=\s*r(#*)"(.*?)"\2;', re.DOTALL)
DIRECTIVE = re.compile(rb"^\s*#\s*(?:pragma|line|include|\d)|\b(?:_Pragma|__pragma)\b")
REVIEWED_SOURCES = {
    ANALYSIS: (
        (ANALYSIS, "crates/svpflow1/src/analyse/gpu_chain.rs", "crates/svpflow1/src/analyse/recalc.rs"),
        "7550b31ec488885ad4e179d0bcb5e305e9d5621238ed9f7c093bb3e269718869",
    ),
    RENDER: (
        (RENDER, "crates/svpflow2/src/gpu/render.rs"),
        "82af0abfde7a1d2c84a511ea0a7adb46c3f9a6de5672b4fa464c8b7f9c2d2498",
    ),
}
type Access = tuple[tuple[int, int], ...]


def reviewed_accesses(name: str, options: str) -> dict[Access, str]:
    if name == "COMPACT":
        reason = "Both enqueue paths upload 41 signed 64-bit parameters, including indices 12 and 14."
        if "SAD_GATED_SATD" in options.split():
            return {((290, 87),): reason, ((290, 99),): reason}
        return {((294, 31), (263, 75)): reason, ((294, 31), (263, 87)): reason}
    if name == "KERNEL":
        reason = "The predictor and clipped radius-three window fit the 50 slots checked before submission."
        return {
            ((172, 31), (157, 23)): reason,
            ((175, 30), (158, 27)): reason,
            ((175, 30), (158, 38)): reason,
        }
    if "UV_PAIR" in options.split():
        reason = "Both 8-bit planes have equal dimensions, guarded x/y and separately checked strides and lengths."
        return {((593, 5),): reason, ((594, 5),): reason}
    return {}


def sources_match_review(tree: Path, filename: str) -> bool:
    paths, expected = REVIEWED_SOURCES[filename]
    if not all((tree / path).is_file() for path in paths):
        return False
    data = b"\0".join((tree / path).read_bytes() for path in paths)
    return hashlib.sha256(data).hexdigest() == expected


def check_changes(changes: list[Diagnostic], expected: dict[Access, str], context: str) -> None:
    for issue in changes:
        site = tuple((position.line, position.column) for position in issue.locations)
        if issue.message != "unsafe buffer access [-Wunsafe-buffer-usage]" or not expected.pop(site, None):
            raise ValueError(f"New OpenCL diagnostic in {context}: {issue}")
    if expected:
        raise ValueError(f"Missing OpenCL buffer diagnostics in {context}: {expected}")


def kernels(root: Path) -> dict[tuple[str, str], bytes]:
    result: dict[tuple[str, str], bytes] = {}
    for path in root.rglob("*.rs"):
        for match in RAW_STRING.finditer(path.read_bytes()):
            body: bytes = match.group(3)
            if re.search(rb"\b(?:__)?kernel\b", body):
                name: bytes = match.group(1)
                key = (path.relative_to(root).as_posix(), name.decode())
                if key in result:
                    raise ValueError(f"Duplicate OpenCL program: {key}")
                result[key] = body
    return result


def diagnostics(filename: str, report: str) -> list[Diagnostic]:
    issues: list[Diagnostic] = []
    for line in report.splitlines():
        match = re.fullmatch(r"<stdin>:(\d+):(\d+): (warning|note): (.+)", line)
        if not match:
            raise ValueError(f"Unexpected OpenCL diagnostic: {line}")
        location = Location(filename, int(match.group(1)), int(match.group(2)))
        severity: str = match.group(3)
        if severity == "warning":
            issues.append(Diagnostic("OpenCL", "clang", match.group(4), (location,)))
        else:
            if not issues:
                raise ValueError(f"Unattributed OpenCL note: {line}")
            issue = issues.pop()
            issues.append(Diagnostic(issue.target, issue.code, issue.message, (*issue.locations, location)))
    return issues


def analyze(filename: str, program: bytes, options: str) -> list[Diagnostic]:
    command = [str(CLANG), *FLAGS, *("-D" + option for option in options.split()), "-"]
    result = subprocess.run(command, input=program, capture_output=True, timeout=30,
                            env={"LC_ALL": "C", "PATH": os.defpath})
    if result.returncode or result.stdout:
        raise ValueError(f"OpenCL compilation failed for {filename} {options}:\n{result.stderr.decode()}")
    return diagnostics(filename, result.stderr.decode())


def check_opencl(source: Path, tree: Path) -> None:
    before, after = kernels(source), kernels(tree)
    if not VARIANTS.keys() <= before.keys() or before.keys() != after.keys():
        raise ValueError("Incomplete OpenCL coverage")
    for path in tree.rglob("*.cl"):
        if path.read_bytes() != (source / path.relative_to(tree)).read_bytes():
            raise ValueError(f"Missing OpenCL coverage for {path.name}")
    for key, program in after.items():
        original = before[key]
        if original == program:
            continue
        if key not in VARIANTS:
            raise ValueError(f"Missing OpenCL coverage for {key}")
        filename, name = key
        mapping = unchanged_lines({filename: original}, {filename: program})
        for number, line in enumerate(program.splitlines(), 1):
            if number not in mapping[filename] and DIRECTIVE.search(line):
                raise ValueError(f"Unexpected OpenCL directive in {name}:{number}")
        reviewed = sources_match_review(tree, filename)
        upstream = accesses = 0
        for options in VARIANTS[key]:
            baseline = Counter(analyze(filename, original, options))
            if "UV_PAIR" in options.split():
                baseline |= Counter(analyze(filename, original, options + " BLEND"))
            patched = analyze(filename, program, options)
            changes = new_diagnostics(list(baseline.elements()), patched, mapping)
            expected = reviewed_accesses(name, options) if reviewed else {}
            check_changes(changes, expected, f"{name} {options}")
            upstream += len(patched) - len(changes)
            accesses += len(changes)
        print(f"OpenCL {name}: {len(VARIANTS[key])} variants, {upstream} upstream diagnostics, "
              f"{accesses} reviewed buffer diagnostics")


if __name__ == "__main__":
    check_opencl(Path(sys.argv[1]), Path(sys.argv[2]))
