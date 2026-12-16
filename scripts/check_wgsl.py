from collections import Counter
from pathlib import Path
import re
import subprocess
import sys
import tempfile

from build_types import array, fields, json_fields, text
from check_rust import line_mapping


MODULE = "crates/svpflow-wasm/webgpu.js"
CHECKER = Path(__file__).with_name("wgsl.mts").resolve()
TEMPLATE = re.compile(r"^const (\w+) = `([^`]*)`;$", re.MULTILINE)
SPECIALIZATION = re.compile(r'\bshader\.replaceAll\("([\w.]+)",\s*"(\d+u)"\)')
SHADER_USE = re.compile(r"\b(?:shader|blendShader|createShaderModule|entryPoint)\b")
type Warning = tuple[int, int, str]


def programs(script: str) -> dict[str, str]:
    templates = [match.groups("") for match in TEMPLATE.finditer(script)]
    modes = [match.groups("") for match in SPECIALIZATION.finditer(script)]
    if [name for name, _ in templates] != ["shader", "blendShader"] or len(modes) != 1:
        raise ValueError(f"{MODULE}: incomplete WGSL coverage")
    render, blend = (code for _, code in templates)
    for code in (render, blend):
        if "\\" in code or "${" in code:
            raise ValueError(f"{MODULE}: dynamic source prevents WGSL coverage")
    field, value = modes[0]
    return {"render": render, "render-specialized": render.replace(field, value), "blend": blend}


def warning(value: object) -> Warning:
    record = fields(value, "WGSL warning")
    line = record.get("lineNum")
    column = record.get("linePos")
    if type(line) is not int or line < 1 or type(column) is not int or column < 1:
        raise ValueError("Unattributed WGSL warning")
    return line, column, text(record.get("message"), "WGSL warning")


def validate(node: Path, validator: Path, name: str, code: str) -> list[Warning]:
    entry = name.partition("-")[0]
    with tempfile.TemporaryDirectory() as working:
        result = subprocess.run(
            [node, CHECKER, validator, entry], input=code, text=True, capture_output=True,
            cwd=working, env={"HOME": working, "TMPDIR": working}, timeout=30
        )
        path = Path(working) / "wgsl.json"
        if result.returncode or result.stderr:
            raise ValueError(f"{MODULE} {name} (exit {result.returncode}): {result.stderr}{result.stdout}")
        if not path.is_file():
            raise ValueError(f"{MODULE} {name}: missing WGSL report")
        report = json_fields(path.read_bytes())
    warnings = [warning(item) for item in array(report.get("warnings"), "WGSL warnings")]
    if report.get("entryPoint") != entry or (result.stdout and not warnings):
        raise ValueError(f"Unexpected WGSL report for {name}: {result.stdout}")
    if result.stdout:
        print(result.stdout, end="")
    return warnings


def shader_uses(script: str) -> list[str]:
    return [line for line in TEMPLATE.sub("", script).splitlines() if SHADER_USE.search(line)]


def check_wgsl(source: Path, tree: Path, node: Path, validator: Path) -> None:
    stock = (source / MODULE).read_text()
    patched = (tree / MODULE).read_text()
    if shader_uses(stock) != shader_uses(patched):
        raise ValueError(f"{MODULE}: shader construction changed, verify WGSL coverage")
    original = programs(stock)
    for name, code in programs(patched).items():
        before = original[name]
        mapping = line_mapping(before.encode(), code.encode())
        for number, statement in enumerate(code.splitlines(), 1):
            if number not in mapping and re.search(r"\bdiagnostic\b", statement):
                raise ValueError(f"{MODULE} {name}:{number}: WGSL diagnostic control forbidden")
        diagnostics = validate(node, validator, name, code)
        baseline = Counter(validate(node, validator, name, before)) if before != code else Counter(diagnostics)
        for line, column, detail in diagnostics:
            previous = mapping.get(line, 0), column, detail
            if not baseline[previous]:
                raise ValueError(f"{MODULE} {name}:{line}:{column}: {detail}")
            baseline[previous] -= 1
        print(f"WGSL {name}: no new diagnostics")


if __name__ == "__main__":
    check_wgsl(Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3]), Path(sys.argv[4]))
