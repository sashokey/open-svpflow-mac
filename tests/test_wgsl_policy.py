import os
from pathlib import Path
import subprocess
import sys
import tempfile
from typing import override
import unittest


ROOT = Path(__file__).resolve().parents[1]
MODULE = "crates/svpflow-wasm/webgpu.js"
VALID = "let sampleValue = 2u;"
WARNING = "return;\nlet unused = 0u;"


def fixture(render: str = VALID, blend: str = VALID) -> str:
    return f"""
const shader = `
struct Options {{ selection: u32 }}
@group(0) @binding(0) var<uniform> options: Options;
@compute @workgroup_size(1) fn render() {{
{render}
}}
`;
const blendShader = `
@compute @workgroup_size(1) fn blend() {{
{blend}
}}
`;
const special = shader.replaceAll("options.selection", "1u");
"""


class WgslPolicyTests(unittest.TestCase):
    @override
    def setUp(self) -> None:
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name).resolve()
        self.node = Path(os.environ["OPEN_SVPFLOW_NODE"])
        self.validator = Path(os.environ["OPEN_SVPFLOW_CHECKS"]) / "wgsl/dist/darwin-universal/dawn.node"

    def check(self, after: str, before: str = fixture()) -> subprocess.CompletedProcess[str]:
        for directory, data in (("source", before), ("engine", after)):
            path = self.root / directory / MODULE
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(data)
        return subprocess.run(
            [sys.executable, "-B", "-Werror", ROOT / "scripts/check_wgsl.py",
             self.root / "source", self.root / "engine", self.node, self.validator],
            cwd=self.root, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=30
        )

    def rejects(self, after: str, reason: str) -> None:
        result = self.check(after)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(reason, result.stdout)

    def test_unchanged_programs_still_require_valid_shader_types(self) -> None:
        invalid = fixture(blend="let value: u32 = true;")
        result = self.check(invalid, invalid)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("cannot initialize", result.stdout)

    def test_blend_type_error(self) -> None:
        self.rejects(fixture(blend="let value: u32 = true;"), "cannot initialize")

    def test_only_the_specialized_render_fails(self) -> None:
        self.rejects(fixture("let ratio = 2u / (options.selection - 1u);"), "division by zero")

    def test_warning_is_fatal(self) -> None:
        self.rejects(fixture(WARNING), "code is unreachable")

    def test_moved_upstream_warning_is_not_new(self) -> None:
        result = self.check(fixture(VALID + "\n" + WARNING), fixture(WARNING))
        self.assertEqual(result.returncode, 0, result.stdout)

    def test_missing_entry_point(self) -> None:
        self.rejects(fixture().replace("fn render", "fn other"), "Entry point")

    def test_diagnostic_controls_are_rejected(self) -> None:
        self.rejects(fixture().replace("struct Options", "diagnostic(off, unreachable_code);\nstruct Options"),
                     "diagnostic control")

    def test_unchecked_shader_sources_are_rejected(self) -> None:
        for data in (fixture("${runtimeCode}"), fixture().replace("blendShader", "missing"),
                     fixture().replace("replaceAll", "replace"), fixture() + "const third = ``;\n",
                     fixture() + "device.createShaderModule({code: dynamicText});\n"):
            with self.subTest(data=data):
                self.rejects(data, "WGSL coverage")

    def test_missing_report(self) -> None:
        self.node = Path("/usr/bin/true")
        self.rejects(fixture("let sampleValue = 3u;"), "missing WGSL report")

    def test_missing_validator(self) -> None:
        self.validator = self.root / "missing.node"
        self.rejects(fixture("let sampleValue = 3u;"), "missing.node")


if __name__ == "__main__":
    unittest.main()
