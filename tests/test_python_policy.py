from pathlib import Path
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "scripts"))


class PythonPolicyTests(unittest.TestCase):
    def setUp(self) -> None:
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name).resolve()
        self.checks = Path(os.environ["OPEN_SVPFLOW_CHECKS"])

    def check(self) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            [sys.executable, "-B", "-Werror", ROOT / "scripts/check_python.py", self.root, self.checks],
            cwd=self.root, capture_output=True, text=True, timeout=60
        )

    def test_any_rejected_in_each_source_group(self) -> None:
        for directory in ("player", "scripts", "tests", "new"):
            file = self.root / directory / (directory + ".py")
            file.parent.mkdir()
            file.write_text("from typing import Any\nx: Any = 1\n")
        (self.root / "player/graph.vpy").write_text("fps: int = 'bad'\n")
        result = self.check()
        self.assertNotEqual(result.returncode, 0)
        for name in ("player.py", "scripts.py", "tests.py", "new.py", "graph.vpy"):
            self.assertIn(name, result.stdout)
        self.assertIn("explicit-any", result.stdout)

    def test_invalid_vapoursynth_plugin_argument(self) -> None:
        shutil.copytree(ROOT / "checks/python", self.root / "checks/python")
        (self.root / "graph.vpy").write_text("import vapoursynth as vs\nvs.core.std.LoadPlugin(path=42)\n")
        result = self.check()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("arg-type", result.stdout)

    def test_untyped_import(self) -> None:
        (self.root / "app.py").write_text("from untyped import Clip\ndef read(x: Clip) -> None: pass\n")
        result = self.check()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("no-any-unimported", result.stdout)

    def test_implicit_erasure_is_rejected(self) -> None:
        (self.root / "app.py").write_text(
            "import json\nitems: list = []\ndef parse(x): return x\nprint(json.loads('null'))\n"
        )
        result = self.check()
        self.assertNotEqual(result.returncode, 0)
        for diagnostic in ("type-arg", "no-untyped-def", "Expression has type"):
            self.assertIn(diagnostic, result.stdout)

    def test_per_file_suppression_cannot_disable_policy(self) -> None:
        (self.root / "app.py").write_text("# mypy: ignore-errors\nx: str = 5\n")
        result = self.check()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("suppression", result.stderr)

    def test_decorator_and_cast_cannot_bypass_validation(self) -> None:
        for source in (
            "from typing import no_type_check as quiet\n@quiet\ndef bad(x: str) -> int: return x\n",
            "import typing as t\nimport json\nx = t.cast(int, json.loads('false'))\n",
            "from json import loads as parse\nx: int = parse('false')\n",
        ):
            with self.subTest(source=source):
                (self.root / "app.py").write_text(source)
                result = self.check()
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("validation", result.stderr)

    def test_removed_command_flags_or_relaxed_config_are_rejected(self) -> None:
        import check_python

        config = self.root / "mypy.ini"
        original = check_python.CONFIG.read_text()
        (self.root / "app.py").write_text("fps: int = 48\n")
        for flag in check_python.FLAGS:
            reduced = tuple(value for value in check_python.FLAGS if value != flag)
            with self.subTest(flag=flag), patch.object(check_python, "FLAGS", reduced):
                with self.assertRaisesRegex(ValueError, "configuration"):
                    check_python.run_mypy(self.root, self.checks / "python")
        config.write_text(original.replace("disallow_any_expr = True", "disallow_any_expr = False"))
        with patch.object(check_python, "CONFIG", config), self.assertRaisesRegex(ValueError, "configuration"):
            check_python.run_mypy(self.root, self.checks / "python")

    def test_untyped_decorator_cannot_erase_an_annotated_function(self) -> None:
        (self.root / "decorate.py").write_text(
            "def erase(f): return f\n@erase\ndef play(fps: int) -> int: return fps\n"
        )
        result = self.check()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("untyped-decorator", result.stdout)

    def test_valid_program_ignores_external_configuration(self) -> None:
        (self.root / "app.py").write_text("fps: int = 48\n")
        (self.root / "mypy.ini").write_text("[mypy]\ninvalid_setting = True\n")
        result = self.check()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertNotIn("invalid_setting", result.stderr)

    def test_build_stops_on_python_diagnostics_with_or_without_verification(self) -> None:
        import build
        import engine
        import registry

        shutil.copyfile(ROOT / "dependencies.lock", self.root / "dependencies.lock")
        (self.root / "probe.py").write_text("fps: int = 'bad'\n")

        class LocalTools:
            def __init__(self, pins: object, work: Path, verify: bool) -> None:
                self.checks = self
                self.python = self_checks / "python"

            def prepare(self, cache: Path) -> None:
                pass

        def unexpected(*args: object) -> None:
            self.fail("Build continued despite the Python diagnostic")

        self_checks = self.checks
        for mode in ([], ["--verify"]):
            args = ["build.py", str(self.root.parent / "output"), *mode]
            with (self.subTest(mode=mode), patch.object(sys, "argv", args), patch.object(build, "ROOT", self.root),
                  patch.object(build, "Toolchain", LocalTools), patch.object(engine, "materialize", return_value=self.root),
                  patch.object(registry, "fetch", unexpected),
                  self.assertRaisesRegex(ValueError, "Python type checking failed")):
                build.main()


if __name__ == "__main__":
    unittest.main()
