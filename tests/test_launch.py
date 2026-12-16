import io
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
from typing import override
import unittest
from unittest.mock import patch


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "player"))
import launch
import policy
import session
import settings_api


class RuntimeDiscoveryTests(unittest.TestCase):
    def test_isolated_probe_uses_the_checked_module_and_vspipe_interpreter(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "vspipe").write_text("#!/usr/bin/env python-custom\n")
            (root / "vspipe").chmod(0o700)
            python = root / "python-custom"
            python.touch(mode=0o700)
            library = root / "libvsscript.dylib"
            library.touch()
            commands: list[list[str]] = []

            def execute(args: list[str], **kwargs: object) -> subprocess.CompletedProcess[str]:
                commands.append(args)
                found = str(library) if args[0] == str(python) else ""
                return subprocess.CompletedProcess(args, 0, found, "")

            with patch.object(subprocess, "run", execute):
                result = launch.runtime_environment(environment={"PATH": directory})
            expected = [[name, "-I", "-B", str(ROOT / "player/dependencies.py")] for name in (sys.executable, str(python))]
            self.assertEqual(commands, expected)
            self.assertEqual(result["VSSCRIPT_PATH"], str(library.resolve()))


class LaunchTests(unittest.TestCase):
    @override
    def setUp(self) -> None:
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.plugins = Path(directory.name)
        for name in ("libsvpflow1_vs.dylib", "libsvpflow2_vs.dylib"):
            (self.plugins / name).write_bytes(b"fixture")
        self.commands: list[list[str]] = []
        environment: dict[str, str] = {}
        self.enterContext(patch.object(launch, "runtime_environment", return_value=environment))
        self.enterContext(patch.object(subprocess, "run", self.run_player))
        self.plugin_options = ["--plugin-dir", str(self.plugins)]

    def run_player(self, command: list[str], *, env: dict[str, str]) -> subprocess.CompletedProcess[bytes]:
        self.commands.append(command)
        return subprocess.CompletedProcess(command, 0)

    def test_cli_preserves_url_and_overrides_json_depth_and_backend(self) -> None:
        url = "https://example.invalid/video%20file.mkv?value=a+b"
        options = ["--bits", "10", "--backend", "cpu", "--mpv-option=--vf=lavfi=[crop=319:191:0:0:exact=1]",
                   "--mpv-option=--vf-add=hflip", "--", url]
        with patch.object(shutil, "which", return_value="/external/mpv"):
            self.assertEqual(launch.main(self.plugin_options + options), 0)
        command, = self.commands
        expected = ["--", url]
        self.assertEqual(command[-2:], expected)
        self.assertTrue(any(value.endswith("/player/compat.lua") for value in command if value.startswith("--script=")))
        vf = next(value for value in command if value.startswith("--vf-add="))
        self.assertLess(command.index("--vf=lavfi=[crop=319:191:0:0:exact=1]"), command.index(vf))
        self.assertLess(command.index(vf), command.index("--vf-add=hflip"))
        match = re.search(r":user-data=%[0-9]+%(.+)$", vf)
        if match is None:
            self.fail("Missing graph user data")
        payload = policy.decode_payload(match.group(1))
        self.assertEqual(payload["settings"]["output_bits"], 10)
        self.assertEqual(payload["settings"]["backend"], "cpu")

    def test_versioned_application_settings_can_be_used_by_the_source_cli(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            defaults = settings_api.default_document()
            document = {**defaults, "playback": {**defaults["playback"], "profile": "original"}}
            configuration = Path(directory) / "settings.json"
            configuration.write_text(json.dumps(document))
            with patch.object(shutil, "which", return_value="/external/mpv"):
                self.assertEqual(launch.main(self.plugin_options + ["--settings", str(configuration), "--", "memory://fixture"]), 0)
            command, = self.commands
            self.assertTrue(any(arg.startswith("--vf-add=") for arg in command))

    def test_cli_migrates_all_retired_shader_profiles_at_file_load(self) -> None:
        for settings in ({"schema": 2, "fi_shader": 90}, {"schema": 1, "native": {"smooth": {"algo": 99}}},
                         {"schema": 2, "native": {"smooth": {"algo": 100}}}):
            with self.subTest(settings=settings):
                configuration = self.plugins / "profile.json"
                configuration.write_text(json.dumps(settings))
                loaded = policy.read_settings(configuration)
                options = policy.engine_options(loaded, 24, 48, 8)
                smooth: object = json.loads(options["smooth"])
                self.assertEqual(session.require_object(smooth)["algo"], 23)
                saved: object = json.loads(configuration.read_text())
                self.assertEqual(saved, settings)

    def test_multiple_sources_form_one_ordered_external_playlist(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            first = Path(directory) / "first movie.mkv"
            second = Path(directory) / "second ü.mkv"
            first.write_bytes(b"fixture")
            second.write_bytes(b"fixture")
            with patch.object(shutil, "which", return_value="/external/mpv"):
                self.assertEqual(launch.main(self.plugin_options + ["--", str(first), str(second)]), 0)
            expected = ["--", str(first.resolve()), str(second.resolve())]
            command, = self.commands
            self.assertEqual(command[-3:], expected)

    def test_playlist_constructs_the_filter_chain_once(self) -> None:
        with patch.object(policy, "interpolation_filters", wraps=policy.interpolation_filters) as filters:
            movies = ["memory://first", "memory://second", "memory://third"]
            self.assertEqual(launch.main(self.plugin_options + ["--", *movies]), 0)
        command, = self.commands
        expected = ["--", *movies]
        self.assertEqual(command[-4:], expected)
        self.assertEqual(filters.call_count, 1)

    def test_invalid_later_source_prevents_any_player_launch(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            first = Path(directory) / "first.mkv"
            first.write_bytes(b"fixture")
            error = io.StringIO()
            with patch.object(sys, "stderr", error), self.assertRaises(SystemExit) as stopped:
                launch.main(self.plugin_options + ["--", str(first), str(Path(directory) / "missing.mkv")])
            self.assertEqual(stopped.exception.code, 2)
            self.assertIn("readable local movie", error.getvalue())
            self.assertFalse(self.commands)

    def test_removed_profile_cannot_select_original_playback(self) -> None:
        error = io.StringIO()
        with patch.object(sys, "stderr", error), self.assertRaises(SystemExit) as stopped:
            launch.main(self.plugin_options + ["--profile", "original", "--", "memory://fixture"])
        self.assertEqual(stopped.exception.code, 2)
        self.assertIn("unrecognized arguments: --profile", error.getvalue())
        self.assertFalse(self.commands)


if __name__ == "__main__":
    unittest.main()
