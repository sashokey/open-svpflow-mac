from collections import Counter
from collections.abc import Mapping, Sequence
from dataclasses import dataclass
from difflib import SequenceMatcher
import hashlib
from pathlib import Path
import re
import subprocess

from build_types import BuildLock, array, fields, json_fields, strings, text
from engine import cargo_environment, verified_tree
from toolchain import Toolchain


LINTS = (
    "clippy::all", "clippy::pedantic", "clippy::unwrap_used", "clippy::expect_used",
    "unsafe-op-in-unsafe-fn",
)
CONFIGURATIONS = ((), ("--no-default-features", "--exclude", "svpflow-wasm"),
                  ("--no-default-features", "--features", "svpflow2/blend"),
                  ("--no-default-features", "--features", "svpflow2/still"))


@dataclass(frozen=True)
class Location:
    file: str
    line: int
    column: int
    end_line: int | None = None
    end_column: int | None = None

    def original(self, mapping: "LineMap") -> "Location":
        lines = mapping.get(self.file)
        if lines is None:
            return self
        end = None if self.end_line is None else lines.get(self.end_line, 0)
        return Location(self.file, lines.get(self.line, 0), self.column, end, self.end_column)


@dataclass(frozen=True)
class Diagnostic:
    target: str
    code: str
    message: str
    locations: tuple[Location, ...]


def positive(value: object) -> int:
    if type(value) is not int or value < 1:
        raise ValueError("Invalid Clippy position")
    return value


def locations(message: dict[str, object]) -> tuple[Location, ...]:
    result = []
    for value in array(message.get("spans"), "spans"):
        span = fields(value, "span")
        if span.get("is_primary") is not True:
            continue
        while True:
            result.append(Location(text(span.get("file_name"), "file"), positive(span.get("line_start")),
                                   positive(span.get("column_start")), positive(span.get("line_end")),
                                   positive(span.get("column_end"))))
            if span.get("expansion") is None:
                break
            span = fields(fields(span["expansion"], "expansion").get("span"), "macro call")
    if not result:
        raise ValueError(f"Unattributed warning: {message.get('message')}")
    return tuple(result)


def diagnostic(event: dict[str, object]) -> Diagnostic | None:
    message = fields(event.get("message"), "message")
    level = text(message.get("level"), "level")
    if level in ("note", "help", "failure-note"):
        return None
    if level != "warning":
        raise ValueError(f"Compiler failure: {message.get('rendered')}")
    target = text(fields(event.get("target"), "target").get("name"), "target name")
    if message.get("code") is None:
        raise ValueError(f"Unclassified Cargo warning: {message.get('rendered')}")
    code = text(fields(message.get("code"), "code").get("code"), "lint")
    detail = text(message.get("message"), "message")
    return Diagnostic(target, code, detail, locations(message))


def diagnostics(report: bytes, expected: Mapping[str, set[str]] | None = None) -> list[Diagnostic]:
    result: list[Diagnostic] = []
    targets: dict[str, set[str]] = {}
    finished = False
    for line in report.splitlines():
        event = json_fields(line)
        reason = text(event.get("reason"), "reason")
        if finished:
            raise ValueError("Unexpected data after Cargo completion")
        if reason == "build-finished":
            if event.get("success") is not True:
                raise ValueError("Clippy failed")
            finished = True
        elif reason == "compiler-message":
            issue = diagnostic(event)
            if issue is not None:
                result.append(issue)
        elif reason == "compiler-artifact":
            name = text(fields(event.get("target"), "target").get("name"), "target name")
            targets[name] = set(strings(event.get("features"), "features"))
        elif reason != "build-script-executed":
            raise ValueError(f"Unexpected Cargo event: {reason}")
    if not finished:
        raise ValueError("Incomplete Cargo output")
    if expected is not None:
        for name, enabled in expected.items():
            if targets.get(name) != enabled:
                raise ValueError(f"Missing target or wrong features for {name}: {targets.get(name)}")
    return result


type LineMap = dict[str, dict[int, int]]


def line_mapping(before: bytes, after: bytes) -> dict[int, int]:
    matcher = SequenceMatcher(None, before.splitlines(), after.splitlines(), autojunk=False)
    return {right + k: left + k for left, right, count in matcher.get_matching_blocks()
            for k in range(1, count + 1)}


def unchanged_lines(before: dict[str, bytes], after: dict[str, bytes]) -> LineMap:
    return {name: line_mapping(before.get(name, b""), content) for name, content in after.items()
            if name.endswith(".rs") and before.get(name) != content}


def reduced_count(previous: Diagnostic, current: Diagnostic) -> bool:
    if current.code not in ("clippy::too_many_lines", "clippy::too_many_arguments"):
        return False
    if (previous.target, previous.code, previous.locations) != (current.target, current.code, current.locations):
        return False
    pattern = r"(?<=\()\d+(?=/\d+\))"
    old = re.search(pattern, previous.message)
    new = re.search(pattern, current.message)
    if old is None or new is None:
        return False
    return (previous.message[:old.start()] == current.message[:new.start()]
            and previous.message[old.end():] == current.message[new.end():]
            and int(new.group()) < int(old.group()))


def new_diagnostics(before: Sequence[Diagnostic], after: Sequence[Diagnostic], mapping: LineMap) -> list[Diagnostic]:
    remaining = Counter(before)
    result = []
    for issue in after:
        positions = tuple(p.original(mapping) for p in issue.locations)
        original = Diagnostic(issue.target, issue.code, issue.message, positions)
        if remaining[original]:
            remaining[original] -= 1
        elif original.code in ("clippy::too_many_lines", "clippy::too_many_arguments"):
            match = next((p for p, count in remaining.items() if count and reduced_count(p, original)), None)
            if match is None:
                result.append(issue)
            else:
                remaining[match] -= 1
        else:
            result.append(issue)
    return result


def check_insertions(after: dict[str, bytes], mapping: LineMap, approvals: dict[str, object]) -> None:
    unused = set(approvals)
    for name, unchanged in mapping.items():
        changed = [line for number, line in enumerate(after[name].splitlines(), 1) if number not in unchanged]
        for line in changed:
            if re.search(rb"\bAny\b|\b(?:allow|expect|unwrap)\s*\(", line):
                raise ValueError(f"Rust type erasure, panic or suppression in {name}")
        if not re.search(rb"\bunsafe\b", after[name]):
            continue
        review = fields(approvals.get(name), "unsafe review for " + name)
        if not text(review.get("reason"), "reason").strip():
            raise ValueError(f"Missing unsafe justification: {name}")
        if hashlib.sha256(after[name]).hexdigest() != review.get("sha256"):
            raise ValueError(f"Rust unsafe review required: {name}")
        unused.remove(name)
    if unused:
        raise ValueError(f"Unused Rust reviews: {sorted(unused)}")


ATOMIC_UPDATES = {
    ("crates/svpflow1/src/analyse/gpu.rs", 39): "ed71f4d411e45f4f8d668d72316d2a556597f5fce8966f4305ef22253cb268e6",
    ("crates/svpflow2/src/gpu.rs", 44): "d8463445a2744f989ccbd7e83531974b73471a2c50f67da39709dee31edda94c",
}


def reviewed_atomic(issue: Diagnostic, after: dict[str, bytes]) -> bool:
    if issue.code != "clippy::incompatible_msrv" or len(issue.locations) != 1:
        return False
    position = issue.locations[0]
    expected = ATOMIC_UPDATES.get((position.file, position.column))
    if not expected or "1.89.0" not in issue.message or "stable since `1.95.0`" not in issue.message:
        return False
    lines = after[position.file].splitlines()
    line = lines[position.line - 1]
    return lines.count(line) == 1 and hashlib.sha256(line).hexdigest() == expected


def clippy_arguments(release: bool, options: tuple[str, ...]) -> list[str]:
    args = ["clippy", "--workspace", "--all-targets", "--no-deps", "--locked", "--offline", "--message-format=json"]
    if release:
        args.append("--release")
    return [*args, *options, "--", *(item for lint in LINTS for item in ("--force-warn", lint))]


def expected_features(options: tuple[str, ...]) -> dict[str, set[str]]:
    targets: dict[str, set[str]] = {"open_svpflow": set(), "svpflow_host": set(), "svpflow_core": set()}
    if "--exclude" not in options:
        targets["svpflow_wasm"] = set()
    targets["svpflow1_vs"] = {"default", "half"} if "--exclude" not in options else set()
    if not options:
        targets["svpflow2_vs"] = {"default", "blend", "still"}
    else:
        targets["svpflow2_vs"] = {options[-1].split("/")[1]} if "--features" in options else set()
    return targets


def analyze(tree: Path, tools: Toolchain, release: bool, options: tuple[str, ...]) -> list[Diagnostic]:
    env = cargo_environment(tree, tools)
    env["PATH"] = f"{tools.checks.clippy.parent}:{tools.cargo.parent}:" + env["PATH"]
    env["CARGO"] = str(tools.cargo)
    env["CARGO_TARGET_DIR"] = str(tools.work / ("clippy-" + tree.name))
    command = [str(tools.cargo), *clippy_arguments(release, options)]
    report = subprocess.run(command, cwd=tree, env=env, stdout=subprocess.PIPE, timeout=600)
    issues = diagnostics(report.stdout, expected_features(options))
    report.check_returncode()
    return issues


def check_rust(source: Path, tree: Path, tools: Toolchain, lock: BuildLock) -> None:
    tools.check_rust()
    before = verified_tree(source, lock["inputs"])
    after = verified_tree(tree, lock["outputs"])
    mapping = unchanged_lines(before, after)
    reviews = Path(__file__).resolve().parents[1] / "checks/rust.json"
    check_insertions(after, mapping, json_fields(reviews.read_bytes()))
    for release in (False, True):
        for options in CONFIGURATIONS:
            baseline = analyze(source, tools, release, options)
            patched = analyze(tree, tools, release, options)
            findings = new_diagnostics(baseline, patched, mapping)
            changes = [issue for issue in findings if not reviewed_atomic(issue, after)]
            if changes:
                raise ValueError("New Rust diagnostics:\n" + "\n".join(sorted(set(map(str, changes)))))
            print(f"Clippy release={release}, options={options}: {len(patched) - len(findings)} upstream, "
                  f"{len(findings)} reviewed try_update MSRV reports (pinned Rust includes 1.95 API), no violations")
    verified_tree(source, lock["inputs"])
    verified_tree(tree, lock["outputs"])
