from pathlib import Path
import os
import subprocess
import sys
import tempfile
from typing import override
import unittest
from unittest.mock import patch


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "scripts"))


class LuaTests(unittest.TestCase):
    @override
    def setUp(self) -> None:
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name).resolve()
        self.lua = Path(os.environ["OPEN_SVPFLOW_CHECKS"]) / "lua/bin/lua-language-server"

    def run_check(self, source: str) -> subprocess.CompletedProcess[str]:
        path = self.root / "additional scripts" / "new.lua"
        path.parent.mkdir(exist_ok=True)
        path.write_text('local mp = require "mp"\n' + source + "\n")
        return subprocess.run(
            [sys.executable, "-B", "-Werror", ROOT / "scripts/check_lua.py", self.root, self.lua],
            cwd=self.root, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60
        )

    def rejects(self, snippet: str, reason: str) -> None:
        result = self.run_check(snippet)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(reason, result.stdout)
        self.assertIn("new.lua", result.stdout)

    def test_unused_arguments_are_checked_in_unopened_files(self) -> None:
        self.rejects("local function width(...) return 1 end\nprint(width(), mp.get_time())", "unused-vararg")

    def test_unknown_global(self) -> None:
        self.rejects("mp_typo.get_time()", "undefined-global")

    def test_dependency_probe_must_pass_luals(self) -> None:
        original = ROOT / "player/dependency_probe.lua"
        self.assertTrue(original.is_file())
        probe = self.root / original.name
        probe.write_text(original.read_text().replace("mp.commandv", "mp_typo.commandv"))
        result = self.run_check("mp.get_time()")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("undefined-global", result.stdout)
        self.assertIn(probe.name, result.stdout)

    def test_accidental_global_assignment(self) -> None:
        self.rejects("UNDECLARED = mp.get_time()", "global-element")

    def test_allowed_player_calls_cannot_hide_new_dynamic_types(self) -> None:
        self.rejects("---@type unknown\nlocal x = mp.get_time()\nprint(x)", "forbidden")

    def test_unknown_api(self) -> None:
        self.rejects("mp.get_proprty('path')", "undefined-field")

    def test_wrong_property_name_type(self) -> None:
        self.rejects("mp.get_property(42)", "param-type-mismatch")

    def test_wrong_callback_type(self) -> None:
        self.rejects("mp.register_event('end-file', 42)", "param-type-mismatch")

    def test_boolean_observer_cannot_accept_a_file_drop(self) -> None:
        self.rejects(
            "---@param name string\n---@param data PlayerDrop\n"
            "local function handle(name, data) print(name, data.files) end\n"
            "mp.observe_property('pause', 'bool', handle)", "param-type-mismatch",
        )

    def test_json_encoder_failure_must_be_handled(self) -> None:
        self.rejects(
            'local utils = require "mp.utils"\nlocal data = utils.format_json({})\nmp.set_property("x", data)',
            "param-type-mismatch",
        )

    def test_untyped_input(self) -> None:
        self.rejects("local unknown_value\nprint(unknown_value, mp.get_time())", "no-unknown")

    def test_graph_report_accepts_only_positive_numeric_rates(self) -> None:
        from smoke_mpv import write_video

        movie = self.root / "sample.y4m"
        write_video(movie)
        (self.root / "cli-attempt").write_text("1")
        for value, expected in (("48", True), ('"48"', False), ("0", False), ("-1", False)):
            (self.root / "graph-1.json").write_text('{"target_fps":' + value + '}')
            command = ["mpv", "--no-config", "--load-scripts=no", "--vo=null", "--ao=null",
                       "--force-window=no", "--macos-app-activation-policy=prohibited", "--ytdl=no",
                       "--script=" + str(ROOT / "tests/smoke_graph_report.lua"), str(movie)]
            with self.subTest(value=value):
                result = subprocess.run(command, env=dict(os.environ, OPEN_SVPFLOW_GRAPH_DIR=str(self.root)),
                                        capture_output=True, text=True, timeout=10, check=True)
                self.assertEqual("OSVP_TARGET_FPS=" in result.stdout, expected, result.stdout)

    def test_suppressions_and_dynamic_types(self) -> None:
        for directive in ("---@diagnostic disable: undefined-global", "---@type any", "---@param x any"):
            with self.subTest(directive=directive):
                self.rejects(directive + "\nlocal x = mp.get_time()\nprint(x)", "forbidden")

    def test_valid_mp_api(self) -> None:
        result = self.run_check('print(mp.get_property("path", ""))')
        self.assertEqual(result.returncode, 0, result.stdout)

    def test_missing_report_and_ignored_source_are_rejected(self) -> None:
        import check_lua

        report = self.root / "report.json"
        with self.assertRaisesRegex(ValueError, "missing"):
            check_lua.verify_report(report, {"new.lua"})
        report.write_text("{}")
        with self.assertRaisesRegex(ValueError, "coverage"):
            check_lua.verify_report(report, {"new.lua"})

    def test_build_rejects_bad_lua_before_fetching_crates(self) -> None:
        from build_probe import assert_rejected

        (self.root / "valid.py").write_text("fps: int = 48\n")
        (self.root / "app.lua").write_text("missing_api()\n")
        assert_rejected(self, self.root, "undefined-global")

    def test_disabled_diagnostics_break_the_build(self) -> None:
        import check_lua

        weakened = self.root / ".luarc.json"
        weakened.write_text('{"diagnostics.enable":false}')
        with patch.object(check_lua, "CONFIG", weakened), self.assertRaisesRegex(ValueError, "configuration"):
            check_lua.analyze(self.root, self.lua)


if __name__ == "__main__":
    unittest.main()
