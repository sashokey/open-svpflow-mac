from pathlib import Path
import os
import shutil
import subprocess
import sys
import tempfile
from typing import override
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "scripts"))


class PythonPolicyTests(unittest.TestCase):
    @override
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

    def test_flow_and_override_errors_are_fatal(self) -> None:
        (self.root / "probe.py").write_text(
            "class Base:\n    value: object\n    def width(self) -> int: return 1\n"
            "class Child(Base):\n    value: int\n    def width(self) -> int: return 2\n"
            "def resolution(valid: bool) -> int:\n    if valid: size = 1\n    return size\n"
        )
        result = self.check()
        self.assertNotEqual(result.returncode, 0)
        for code in ("possibly-undefined", "mutable-override", "explicit-override"):
            self.assertIn(code, result.stdout)

    def test_decoder_aliases_cannot_claim_a_concrete_return_type(self) -> None:
        for code in ("print(json.loads('null'))", "read = json.loads\nvalue: int = read('false')",
                     "value: int = json.loads('false') if enabled else 0",
                     "value: int = [json.loads('false')][0]"):
            with self.subTest(code=code):
                (self.root / "probe.py").write_text("import json\nenabled = True\n" + code + "\n")
                result = self.check()
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("validation", result.stderr)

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
            "import json\nitems: list = []\ndef parse(x): return x\nprint(getattr(object(), 'unknown'))\n"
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

    def test_decoded_values_cannot_take_a_declared_type_on_trust(self) -> None:
        for path, code in (
            ("tests/fixture.py", "x: int\nx = json.loads('[]')"),
            ("graph.vpy", "x = json.loads('[]')  # type: int"),
            ("player.py", "x: int = json.JSONDecoder().decode('[]')"),
            ("tools.py", "decoder = json.JSONDecoder()\nx: int = decoder.decode('[]')"),
            ("build.py", "from json import loads as parse\nx: int\nx = parse('[]')"),
        ):
            with self.subTest(path=path):
                source = self.root / path
                source.parent.mkdir(parents=True, exist_ok=True)
                source.write_text("import json\n" + code + "\nprint(x + 1)\n")
                result = self.check()
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("validation", result.stderr)
                self.assertIn(path, result.stderr)
                source.write_text("value: object = 0\n")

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
        from build_probe import assert_rejected

        (self.root / "probe.py").write_text("fps: int = 'bad'\n")
        assert_rejected(self, self.root, "Python type checking failed")


if __name__ == "__main__":
    unittest.main()
