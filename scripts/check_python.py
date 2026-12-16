import ast
from collections.abc import Iterator
from pathlib import Path
import os
import re
import subprocess
import sys
import tokenize

from check_tools import CheckTools


CONFIG = Path(__file__).resolve().parents[1] / "mypy.ini"
ERROR_CODES = (
    "deprecated", "exhaustive-match", "explicit-override", "ignore-without-code", "mutable-override",
    "possibly-undefined", "redundant-expr", "redundant-self", "truthy-bool", "truthy-iterable",
    "unimported-reveal", "unused-awaitable",
)
FLAGS = (
    "--strict", "--disallow-any-expr", "--disallow-any-explicit", "--disallow-any-unimported",
    "--disallow-any-decorated", "--disallow-any-generics", "--disallow-subclassing-any",
    "--warn-unreachable", "--strict-bytes", "--strict-equality-for-none",
)


def check_boundaries(path: Path) -> None:
    tree = ast.parse(path.read_bytes(), filename=str(path))
    imports: dict[str, str] = {}
    for node in ast.walk(tree):
        if isinstance(node, (ast.Import, ast.ImportFrom)):
            prefix = node.module + "." if isinstance(node, ast.ImportFrom) and node.module else ""
            for alias in node.names:
                imports[alias.asname or alias.name] = prefix + alias.name

    def qualified_name(expression: ast.expr) -> str:
        if isinstance(expression, ast.Name):
            return imports.get(expression.id, expression.id)
        if isinstance(expression, ast.Attribute):
            return qualified_name(expression.value) + "." + expression.attr
        return ""

    decoder_types = {"json.JSONDecoder", "json.decoder.JSONDecoder"}
    decoders: set[str] = set()
    for node in ast.walk(tree):
        if isinstance(node, (ast.Assign, ast.AnnAssign)) and isinstance(node.value, ast.Call):
            if qualified_name(node.value.func) in decoder_types:
                targets = node.targets if isinstance(node, ast.Assign) else [node.target]
                decoders.update(qualified_name(target) for target in targets if qualified_name(target))

    def is_decoder(expression: ast.Name | ast.Attribute) -> bool:
        module, _, symbol = qualified_name(expression).rpartition(".")
        if module in ("json", "plistlib", "tomllib") and symbol in ("load", "loads"):
            return True
        if not isinstance(expression, ast.Attribute) or expression.attr not in ("decode", "raw_decode"):
            return False
        receiver = expression.value
        if isinstance(receiver, ast.Call):
            return qualified_name(receiver.func) in decoder_types
        return qualified_name(receiver) in decoders | decoder_types

    checked = {
        node.value.func for node in ast.walk(tree)
        if isinstance(node, ast.AnnAssign) and isinstance(node.value, ast.Call)
        and qualified_name(node.annotation) == "object"
    }
    for node in ast.walk(tree):
        if not isinstance(node, (ast.Name, ast.Attribute)):
            continue
        module, _, symbol = qualified_name(node).rpartition(".")
        if module in ("typing", "typing_extensions") and symbol in ("cast", "no_type_check", "no_type_check_decorator"):
            raise ValueError(f"Type validation bypass in {path}:{node.lineno}")
        if node not in checked and is_decoder(node):
            raise ValueError(f"Decode into object before validation in {path}:{node.lineno}")


def inputs(root: Path) -> Iterator[Path]:
    for path in sorted(root.rglob("*")):
        relative = path.relative_to(root)
        if relative.parts[0] in (".git", ".superpowers") or path.suffix not in (".py", ".vpy", ".pyi"):
            continue
        if path.resolve() != path or not path.is_file():
            raise ValueError(f"Invalid Python source: {relative}")
        check_boundaries(path)
        with path.open("rb") as source:
            for token in tokenize.tokenize(source.readline):
                if token.type == tokenize.COMMENT and re.match(r"#\s*(mypy:|type:\s*ignore)", token.string):
                    raise ValueError(f"Python policy suppression in {relative}:{token.start[0]}")
        yield relative


def run_mypy(root: Path, python: Path) -> int:
    lines = ["[mypy]", *(flag[2:].replace("-", "_") + " = True" for flag in FLAGS)]
    lines.append("enable_error_code = " + ", ".join(ERROR_CODES))
    if CONFIG.read_text().splitlines() != lines:
        raise ValueError("Unexpected mypy configuration")
    modules = os.pathsep.join(str(root / part) for part in ("player", "scripts", "tests", "checks/python"))
    env = {"PATH": os.defpath, "MYPYPATH": modules, "PYTHONPATH": str(python), "PYTHONNOUSERSITE": "1"}
    result = subprocess.run(
        [sys.executable, "-B", "-P", "-S", "-Werror", "-m", "mypy", "--config-file", CONFIG,
         "--no-site-packages", "--no-incremental", "--cache-dir", os.devnull, "--python-version", "3.15",
         *FLAGS, *("--enable-error-code=" + code for code in ERROR_CODES), *inputs(root)],
        cwd=root, env=env, timeout=180
    )
    return result.returncode


def check_python(root: Path, tools: CheckTools) -> None:
    if run_mypy(root, tools.python):
        raise ValueError("Python type checking failed")


if __name__ == "__main__":
    raise SystemExit(run_mypy(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve() / "python"))
