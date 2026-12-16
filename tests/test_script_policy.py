from pathlib import Path
import os
import subprocess
import sys
import tempfile
from typing import override
import unittest
from unittest.mock import patch

from build_probe import ROOT, assert_rejected


class ScriptPolicyTests(unittest.TestCase):
    @override
    def setUp(self) -> None:
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name).resolve()
        self.checks = Path(os.environ["OPEN_SVPFLOW_CHECKS"])

    def rejects(self, path: str, data: str, diagnostic: str) -> None:
        (self.root / path).write_text(data)
        result = subprocess.run(
            [sys.executable, "-B", "-Werror", ROOT / "scripts/check_scripts.py", self.root, self.checks],
            cwd=self.root, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(diagnostic, result.stdout)
        self.assertIn(path, result.stdout)

    def test_unreachable_code_and_unused_labels_are_errors(self) -> None:
        self.rejects("probe.mts", "export function f() { return 1; return 2; }", "TS7027")
        self.rejects("probe.mts", "unused: { console.log(0); }", "TS7028")

    def test_bad_webgpu_type(self) -> None:
        self.rejects("probe.mts", "export const width: number = 'bad'\n", "TS2322")

    def test_untyped_javascript_parameter(self) -> None:
        self.rejects("probe.mjs", "export function read(x) { return x }\n", "TS7006")

    def test_explicit_any_is_rejected(self) -> None:
        self.rejects("probe.mts", "export const clip: any = null\n", "forbidden")

    def test_dynamic_json_needs_a_checked_boundary(self) -> None:
        self.rejects("probe.mts", "export const width: number = JSON.parse('false')\n", "forbidden")

    def test_script_suppression_is_rejected(self) -> None:
        self.rejects("probe.mts", "// @ts-nocheck\nexport const width: number = 'bad'\n", "forbidden")
        self.rejects("install.sh", "#!/bin/bash\n# shellcheck disable=SC2086\necho $HOME\n", "forbidden")

    def test_weakened_typescript_configuration_is_rejected(self) -> None:
        import check_scripts

        config = self.root / "tsconfig.json"
        config.write_text('{"compilerOptions":{"strict":false}}')
        with patch.object(check_scripts, "CONFIG", config), self.assertRaisesRegex(ValueError, "configuration"):
            check_scripts.typescript(self.checks / "ts/lib/tsc", self.root, [])

    def test_unquoted_expansion(self) -> None:
        self.rejects("install.command", '#!/bin/bash\nprintf "%s" $HOME\n', "SC2086")

    def test_bad_patch_is_not_an_upstream_diagnostic(self) -> None:
        from check_scripts import check_webgpu
        path = "crates/svpflow-wasm/webgpu.js"
        for name in ("source", "engine"):
            script = self.root / name / path
            script.parent.mkdir(parents=True)
            data = "export function original(arg) { return arg }\n"
            if name == "engine":
                data = "\n" + data + "export function added(frame) { return frame }\n"
            script.write_text(data)
        with self.assertRaisesRegex(ValueError, "TS7006.*frame"):
            check_webgpu(self.root / "source", self.root / "engine", self.checks / "ts/lib/tsc")

    def test_missing_checker(self) -> None:
        self.checks = self.root / "absent"
        self.rejects("bad.command", "#!/bin/bash\ntrue\n", "shellcheck")

    def test_patch_must_validate_both_external_buffers(self) -> None:
        from check_scripts import check_webgpu

        for name in ("source", "engine"):
            script = self.root / name / "crates/svpflow-wasm/webgpu.js"
            script.parent.mkdir(parents=True)
            data = "const packed = view => view.byteLength;\nexport class Renderer {\n"
            data += "  uploadSources(source0, source1) {\n"
            if name == "engine":
                data += "    return packed(source0) + packed(source1);\n"
            script.write_text(data + "  }\n}\n")
        with self.assertRaisesRegex(ValueError, "TS2345.*unknown"):
            check_webgpu(self.root / "source", self.root / "engine", self.checks / "ts/lib/tsc")

    def test_script_failures_stop_build(self) -> None:
        (self.root / "valid.py").write_text("fps: int = 48\n")
        (self.root / "bad.command").write_text('#!/bin/bash\nprintf "%s" $HOME\n')
        assert_rejected(self, self.root, "SC2086")

    def test_shader_diagnostics_stop_the_build_before_compilation(self) -> None:
        import build
        import engine

        (self.root / "valid.py").write_text("fps: int = 48\n")
        for language in ("wgsl", "opencl"):
            with (self.subTest(language=language), patch.object(build, "check_scripts", return_value=None),
                  patch.object(engine, "verified_tree", return_value=None),
                  patch.object(build, "check_wgsl", side_effect=ValueError("wgsl failed") if language == "wgsl" else None,
                               return_value=None),
                  patch.object(build, "check_opencl", side_effect=ValueError("opencl failed") if language == "opencl" else None,
                               return_value=None)):
                assert_rejected(self, self.root, language + " failed")


if __name__ == "__main__":
    unittest.main()
