import json
import os
import shutil
from pathlib import Path
import subprocess
import sys
import tempfile
from typing import override
import unittest
from unittest.mock import patch


root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / "player"))
import dependencies


class DependencyTests(unittest.TestCase):
    def test_setup_without_the_playback_interpreter(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            resources = Path(directory) / "Open SVPflow.app/Contents/Resources"
            shutil.copytree(root / "player", resources / "player")
            result = subprocess.run(
                ["/usr/bin/python3", "-B", "-I", "-S", root / "tests/fixtures/first_run.py", resources],
                capture_output=True, text=True, timeout=15
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stdout.strip(), "Install Dependencies")

    @override
    def setUp(self) -> None:
        self.assertEqual(Path(dependencies.__file__).resolve(), root / "player/dependencies.py")

    def fixture(self, directory: str) -> tuple[Path, Path]:
        base = Path(directory)
        resources = base / "Open SVPflow.app/Contents/Resources"
        plugins = resources.parent / "Frameworks"
        plugins.mkdir(parents=True)
        (resources / "player").mkdir(parents=True)
        for name in ("libsvpflow1_vs.dylib", "libsvpflow2_vs.dylib"):
            (plugins / name).write_bytes(b"plugin")
        prefix = base / "Homebrew space"
        for relative in ("bin/brew", "bin/mpv", "bin/vspipe", "opt/python/bin/python3", "lib/libvsscript.dylib"):
            path = prefix / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text("#!/bin/sh\nexit 0\n")
            path.chmod(0o755)
        (prefix / "bin/vspipe").write_text("#!" + str(prefix / "opt/python/bin/python3") + "\n")
        (prefix / "bin/mpv").write_bytes(bytes.fromhex("cffaedfe0c000001") + bytes(24))
        return resources, prefix

    def completed(self, args: list[str], text: str = "", returncode: int = 0) -> subprocess.CompletedProcess[str]:
        return subprocess.CompletedProcess(args, returncode, text, "")

    def test_missing_homebrew_returns_setup_without_running_commands(self) -> None:
        with patch.object(dependencies, "find_homebrew", return_value=None), patch.object(subprocess, "run") as run:
            result = dependencies.inspect_environment(root)
        self.assertFalse(result["ready"])
        self.assertTrue(result["needs_homebrew"])
        run.assert_not_called()

    def test_complete_environment_uses_matching_interpreter_and_loads_plugins(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            resources, prefix = self.fixture(directory)
            calls: list[tuple[list[str], dict[str, str], float]] = []

            def execute(args: list[str], *, env: dict[str, str], timeout: float,
                        **kwargs: object) -> subprocess.CompletedProcess[str]:
                calls.append((args, env, timeout))
                if args[1:] == ["--prefix"]:
                    return self.completed(args, str(prefix) + "\n")
                if "--list-properties" in args:
                    return self.completed(args, "playlist\ndropped-files\n")
                if "--vf=help" in args:
                    return self.completed(args, "vapoursynth\nlavfi\n")
                if "--idle=yes" in args:
                    return self.completed(args, "OSVP_LUA_READY")
                probe = {"vsscript": str(prefix / "lib/libvsscript.dylib"), "api": 4, "plugins": True, "machine": "arm64"}
                return self.completed(args, json.dumps(probe))

            with patch.object(dependencies, "find_homebrew", return_value=prefix / "bin/brew"), patch.object(subprocess, "run", execute):
                result = dependencies.inspect_environment(resources)
            self.assertTrue(result["ready"], result)
            self.assertEqual(result["runtime"]["python"], str(prefix / "opt/python/bin/python3"))
            self.assertTrue(any(args[0] == str(prefix / "opt/python/bin/python3") and "-I" in args for args, _, _ in calls))
            probes = [args for args, _, _ in calls if args[0] == str(prefix / "bin/mpv")]
            self.assertEqual(len(probes), 3)
            self.assertIn("--script=" + str(root / "player/dependency_probe.lua"), probes[-1])
            for arguments in probes:
                self.assertIn("--macos-app-activation-policy=prohibited", arguments)
            self.assertTrue(all(env["HOMEBREW_NO_AUTO_UPDATE"] == "1" for _, env, _ in calls))
            self.assertTrue(all(timeout <= 15 for _, _, timeout in calls))

    def test_old_mpv_requests_dependencies_instead_of_reporting_ready(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            resources, prefix = self.fixture(directory)

            def execute(args: list[str], **kwargs: object) -> subprocess.CompletedProcess[str]:
                return self.completed(args, str(prefix) if args[1:] == ["--prefix"] else "playlist\n")

            with patch.object(dependencies, "find_homebrew", return_value=prefix / "bin/brew"), patch.object(subprocess, "run", execute):
                result = dependencies.inspect_environment(resources)
            self.assertFalse(result["ready"])
            self.assertTrue(result["needs_dependencies"])

    def test_native_probe_requires_a_boolean_plugin_result_and_an_integer_api(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            resources, prefix = self.fixture(directory)
            library = str(prefix / "lib/libvsscript.dylib")
            for api, plugins in ((4, "loaded"), (4.0, True)):
                with self.subTest(api=api, plugins=plugins):
                    probe = {"vsscript": library, "machine": "arm64", "api": api, "plugins": plugins}
                    responses = [str(prefix), "dropped-files", "vapoursynth lavfi", "OSVP_LUA_READY", json.dumps(probe)]
                    with (
                        patch.object(dependencies, "find_homebrew", return_value=prefix / "bin/brew"),
                        patch.object(dependencies, "_run", side_effect=responses),
                    ):
                        result = dependencies.inspect_environment(resources)
                    self.assertFalse(result["ready"])
                    self.assertIn("VapourSynth API", result["message"])

    def test_blocked_plugin_is_an_error_not_an_install_request(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            resources, prefix = self.fixture(directory)

            def execute(args: list[str], **kwargs: object) -> subprocess.CompletedProcess[str]:
                if args[1:] == ["--prefix"]:
                    return self.completed(args, str(prefix))
                if "--list-properties" in args:
                    return self.completed(args, "dropped-files\n")
                if "--vf=help" in args:
                    return self.completed(args, "vapoursynth lavfi")
                if "--idle=yes" in args:
                    return self.completed(args, "OSVP_LUA_READY")
                return subprocess.CompletedProcess(args, 1, "", "library load disallowed by system policy")

            with patch.object(dependencies, "find_homebrew", return_value=prefix / "bin/brew"), patch.object(subprocess, "run", execute):
                result = dependencies.inspect_environment(resources)
            self.assertFalse(result["ready"])
            self.assertFalse(result["needs_dependencies"])
            self.assertIn("system policy", result["message"])

    def test_missing_vapoursynth_offers_dependency_installation(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            resources, prefix = self.fixture(directory)

            def execute(args: list[str], **kwargs: object) -> subprocess.CompletedProcess[str]:
                if args[1:] == ["--prefix"]:
                    return self.completed(args, str(prefix))
                if "--list-properties" in args:
                    return self.completed(args, "dropped-files")
                if "--vf=help" in args:
                    return self.completed(args, "vapoursynth lavfi")
                if "--idle=yes" in args:
                    return self.completed(args, "OSVP_LUA_READY")
                return subprocess.CompletedProcess(args, 1, "", "ModuleNotFoundError: No module named 'vapoursynth'")

            with patch.object(dependencies, "find_homebrew", return_value=prefix / "bin/brew"), patch.object(subprocess, "run", execute):
                result = dependencies.inspect_environment(resources)
            self.assertFalse(result["ready"])
            self.assertTrue(result["needs_dependencies"])

    def test_mpv_without_working_lua_does_not_pass_readiness(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            resources, prefix = self.fixture(directory)

            def execute(args: list[str], **kwargs: object) -> subprocess.CompletedProcess[str]:
                if args[1:] == ["--prefix"]:
                    return self.completed(args, str(prefix))
                if "--list-properties" in args:
                    return self.completed(args, "dropped-files")
                if "--vf=help" in args:
                    return self.completed(args, "vapoursynth lavfi")
                if "--idle=yes" in args:
                    return self.completed(args, "")
                probe = {"vsscript": str(prefix / "lib/libvsscript.dylib"), "api": 4, "plugins": True, "machine": "arm64"}
                return self.completed(args, json.dumps(probe))

            with patch.object(dependencies, "find_homebrew", return_value=prefix / "bin/brew"), patch.object(subprocess, "run", execute):
                result = dependencies.inspect_environment(resources)
            self.assertFalse(result["ready"])
            self.assertTrue(result["needs_dependencies"])

    def test_homebrew_setup_only_prints_manual_installation_instructions(self) -> None:
        source = (root / "player/install-homebrew.command").read_text()
        for line in source.splitlines()[1:]:
            self.assertRegex(line, r"^printf '%s\\n' '[^']+'$", "Run only scripts that print literal text")
        result = subprocess.run(["/bin/bash", "-c", source], env={"PATH": ""}, capture_output=True, text=True, timeout=5)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("https://brew.sh/", result.stdout)
        self.assertIn("Retry", result.stdout)

    def test_explicit_dependency_install_refreshes_only_when_mpv_is_incompatible(self) -> None:
        source = (root / "player/install-dependencies.command").read_text()
        self.assertEqual(source.count("brew_bin=/opt/homebrew/bin/brew"), 1)
        for compatible in (False, True):
            with self.subTest(compatible=compatible), tempfile.TemporaryDirectory() as directory:
                prefix = Path(directory) / "external prefix"
                (prefix / "bin").mkdir(parents=True)
                brew = prefix / "bin/brew"
                brew.write_text('#!/bin/bash\nset -eu\nprintf "%s\\n" "$*" >> "$OSVP_BREW_LOG"\ncase "$1" in\n--prefix) printf "%s\\n" "$OSVP_BREW_PREFIX";;\nupdate) : > "$OSVP_BREW_METADATA";;\nupgrade) test -f "$OSVP_BREW_METADATA";;\nesac\n')
                brew.chmod(0o700)
                mpv = prefix / "bin/mpv"
                mpv.write_text('#!/bin/bash\nif [[ "$OSVP_COMPATIBLE" = 1 ]]; then printf "dropped-files\\n"; fi\n')
                mpv.chmod(0o700)
                fixture = source.replace("brew_bin=/opt/homebrew/bin/brew", 'brew_bin="' + str(brew) + '"')
                self.assertNotIn("brew_bin=/opt/homebrew/bin/brew", fixture)
                log = prefix / "calls"
                environment = dict(os.environ, OSVP_BREW_LOG=str(log), OSVP_BREW_PREFIX=str(prefix), OSVP_BREW_METADATA=str(prefix / "metadata"), OSVP_COMPATIBLE=str(int(compatible)))
                result = subprocess.run(["/bin/bash", "-c", fixture], env=environment, capture_output=True, text=True, timeout=5)
                self.assertEqual(result.returncode, 0, result.stderr)
                expected = ["install mpv vapoursynth", "--prefix"]
                if not compatible:
                    expected += ["update", "upgrade mpv"]
                self.assertEqual(log.read_text().splitlines(), expected)

    def test_lua_execution_error_offers_dependency_repair(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            resources, prefix = self.fixture(directory)

            def execute(args: list[str], **kwargs: object) -> subprocess.CompletedProcess[str]:
                if args[1:] == ["--prefix"]:
                    return self.completed(args, str(prefix))
                if "--list-properties" in args:
                    return self.completed(args, "dropped-files")
                if "--vf=help" in args:
                    return self.completed(args, "vapoursynth lavfi")
                return subprocess.CompletedProcess(args, 2, "", "Lua support is unavailable")

            with patch.object(dependencies, "find_homebrew", return_value=prefix / "bin/brew"), patch.object(subprocess, "run", execute):
                result = dependencies.inspect_environment(resources)
            self.assertFalse(result["ready"])
            self.assertTrue(result["needs_dependencies"])

    def test_timeout_returns_actionable_failure(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            resources, prefix = self.fixture(directory)
            with patch.object(dependencies, "find_homebrew", return_value=prefix / "bin/brew"), patch.object(subprocess, "run", side_effect=subprocess.TimeoutExpired(["brew"], 5)):
                result = dependencies.inspect_environment(resources)
            self.assertFalse(result["ready"])
            self.assertIn("timed out", result["message"].lower())


if __name__ == "__main__":
    unittest.main()
