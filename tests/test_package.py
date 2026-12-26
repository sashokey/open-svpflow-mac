import plistlib
import os
from pathlib import Path
import re
import sys
import tempfile
import subprocess
import unittest
import zipfile


root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / "scripts"))
from build_types import ChangeSet, fields, json_fields, string_map, strings
import package_release
import notices


def diagnostic_letters(message: str) -> str:
    return "".join(character for character in message.casefold() if character.isalpha())


class PackageTests(unittest.TestCase):
    def test_player_payload_does_not_assign_a_project_license(self) -> None:
        for name in ("LICENSE", "NOTICE"):
            self.assertNotIn(name, package_release.PAYLOAD)
            self.assertFalse((root / name).exists())

    def test_payload_includes_local_session_and_only_existing_files(self) -> None:
        self.assertIn("player/session.py", package_release.PAYLOAD)
        self.assertIn("player/dependency_probe.lua", package_release.PAYLOAD)
        missing = [name for name in package_release.PAYLOAD if not (root / name).is_file()]
        self.assertFalse(missing)

    def test_bundled_translations_match_settings_and_keep_format_arguments(self) -> None:
        if not Path("/usr/bin/plutil").is_file():
            self.skipTest("macOS strings parser")
        sys.path.insert(0, str(root / "player"))
        try:
            from settings_api import InvalidSetting, describe_settings, validate_fixed_rate
        finally:
            sys.path.pop(0)
        description = describe_settings()
        labels = set(description["limitations"])
        playlist = (root / "player/playlist.lua").read_text(encoding="utf-8")
        errors = {match[1] for match in re.finditer(r'"(mpv could not [^"]+)"', playlist)}
        self.assertEqual(len(errors), 2)
        rate_errors: set[str] = set()
        for value in ("bad", "0", "-1", "1/0", "2147483648", "1/2147483648", 60):
            with self.assertRaises(InvalidSetting) as rejected:
                validate_fixed_rate(value)
            self.assertEqual(rejected.exception.field, "playback.fps")
            rate_errors.add(str(rejected.exception))
        self.assertEqual(len(rate_errors), 3)
        english_reasons = {diagnostic_letters(key) for key in rate_errors}
        errors.update(rate_errors)
        labels.update(errors)
        for field in description["fields"]:
            labels.add(field["label"])
            labels.update(option["label"] for option in field.get("options", []))
            if field.get("help"):
                labels.add(field["help"])
        for path in (root / "macos/Sources/OpenSVPflow").glob("*.swift"):
            labels.update(match[1] for match in re.finditer(r'AppText\("([^"\\]+)"\)', path.read_text(encoding="utf-8")))
        expected = None
        for locale in package_release.LOCALIZATIONS:
            with self.subTest(locale=locale):
                catalog = root / "macos/Localizations" / (locale + ".lproj") / "Localizable.strings"
                data = subprocess.check_output(["/usr/bin/plutil", "-convert", "json", "-o", "-", "--", str(catalog)], timeout=10)
                translations = string_map(json_fields(data), locale)
                self.assertFalse(labels - translations.keys(), labels - translations.keys())
                rate_messages = {diagnostic_letters(translations[key]) for key in rate_errors}
                self.assertNotIn("", rate_messages)
                self.assertEqual(len(rate_messages), len(rate_errors))
                for key in rate_errors:
                    self.assertEqual(translations[key].count("%"), key.count("%"), key)
                    if locale == "en":
                        self.assertEqual(translations[key], key)
                if locale != "en":
                    self.assertTrue(rate_messages.isdisjoint(english_reasons))
                if expected is None:
                    expected = set(translations)
                self.assertEqual(translations.keys(), expected)
                self.assertTrue(all(value.strip() for value in translations.values()))
                for key, value in translations.items():
                    self.assertEqual(key.count("%@"), value.count("%@"), key)
                if locale != "en":
                    self.assertNotEqual(translations["Playback"], "Playback")
                    for message in errors:
                        self.assertNotEqual(diagnostic_letters(translations[message]), diagnostic_letters(message))

    def test_distribution_contains_one_app_with_external_runtime_dependencies(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / "source"
            source.mkdir()
            for name in (*package_release.PAYLOAD, "docs/usage.md"):
                path = source / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(name)
            localizations = {"en", "zh-Hans", "hi", "es", "ar", "fr", "bn", "pt-PT", "id", "ur", "ru", "de", "ja"}
            for locale in localizations:
                catalog = source / "macos/Localizations" / (locale + ".lproj") / "Localizable.strings"
                catalog.parent.mkdir(parents=True)
                catalog.write_text('"Playback" = "' + locale + '";\n')
            libraries = Path(directory) / "libraries"
            libraries.mkdir()
            for name in package_release.PLUGINS:
                (libraries / name).write_bytes(b"native-plugin")
            executable = Path(directory) / "OpenSVPflow"
            executable.write_bytes(b"native-launcher")
            executable.chmod(0o755)
            icons = Path(directory) / "icons"
            icons.mkdir()
            (icons / "OpenSVPflow.icns").write_bytes(b"app-icon")
            (icons / "StatusIconTemplate.png").write_bytes(b"status-icon")
            materials = {"open-svpflow/LICENSE": b"fixture", "open-svpflow/changes.json": b"{}",
                         "crates/sample/LICENSE": b"sample", "rust/COPYRIGHT-library.html": b"example"}
            app = package_release.assemble_bundle(source, libraries, executable, icons, Path(directory) / "build", "1.11.2", materials)
            result = package_release.archive_bundle(app, Path(directory) / "dist", "1.11.2")
            self.assertEqual(result.name, "open-svpflow-1.11.2-arm64.zip")
            with zipfile.ZipFile(result) as archive:
                names = archive.namelist()
                roots = {name.split("/")[0] for name in names}
                expected_roots = {"Open SVPflow.app"}
                self.assertEqual(roots, expected_roots)
                prefix = "Open SVPflow.app/Contents/"
                self.assertEqual(archive.read(prefix + "Frameworks/libsvpflow1_vs.dylib"), b"native-plugin")
                self.assertEqual(archive.read(prefix + "Resources/player/settings_api.py"), b"player/settings_api.py")
                for name, value in materials.items():
                    self.assertEqual(archive.read(prefix + "Resources/ThirdParty/" + name), value)
                for name in ("LICENSE", "NOTICE", "CRATES.txt"):
                    self.assertNotIn(prefix + "Resources/" + name, names)
                self.assertIn(prefix + "Resources/player/playback.lua", names)
                self.assertIn(prefix + "Resources/player/playback_quality.lua", names)
                self.assertIn(prefix + "Resources/player/playlist.lua", names)
                self.assertFalse(any("docs/" in name or "__pycache__" in name for name in names))
                self.assertFalse(any(name.endswith("/mpv") or name.endswith("/python3") or "libvsscript" in name for name in names))
                self.assertFalse(any(name.startswith(prefix + "Helpers/") for name in names))
                self.assertTrue(archive.getinfo(prefix + "MacOS/OpenSVPflow").external_attr >> 16 & 0o111)
                raw: object = plistlib.loads(archive.read(prefix + "Info.plist"))
                metadata = fields(raw, "Info.plist")
                self.assertNotIn("NSLocalNetworkUsageDescription", metadata)
                self.assertEqual(metadata["CFBundleExecutable"], "OpenSVPflow")
                self.assertEqual(metadata["CFBundleShortVersionString"], "1.11.2")
                self.assertEqual(metadata["CFBundleVersion"], "1.11.2")
                self.assertEqual(metadata["OpenSVPflowReleaseVersion"], "1.11.2")
                self.assertEqual(metadata["LSMinimumSystemVersion"], "26.0")
                locales = strings(metadata["CFBundleLocalizations"], "CFBundleLocalizations")
                self.assertEqual(set[str](locales), localizations)
                for locale in localizations:
                    name = "Resources/" + locale + ".lproj/Localizable.strings"
                    self.assertEqual(archive.read(prefix + name), ('"Playback" = "' + locale + '";\n').encode())
                self.assertFalse(any(name.endswith("/InfoPlist.strings") for name in names))

    def test_invalid_version_fails_before_output_creation(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "output"
            for version in ("../escape", "v23", "23.0.0", "1.23.0", "1.23.1-dev"):
                with self.subTest(version=version):
                    with self.assertRaisesRegex(ValueError, "Invalid release version"):
                        package_release.archive_bundle(Path(directory), output, version)
                    self.assertFalse(output.exists())

    def test_native_archive_extraction_preserves_application_execution(self) -> None:
        if not Path("/usr/bin/ditto").is_file():
            self.skipTest("macOS archive extraction")
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            app = root / package_release.APP_NAME
            executable = app / "Contents/MacOS/OpenSVPflow"
            executable.parent.mkdir(parents=True)
            executable.write_bytes(b"executable fixture")
            executable.chmod(0o755)
            archive = package_release.archive_bundle(app, root / "dist", "1.23.1")
            subprocess.run(["/usr/bin/ditto", "-x", "-k", str(archive), str(root / "extracted")], check=True, timeout=10)
            extracted = root / "extracted" / package_release.APP_NAME / "Contents/MacOS/OpenSVPflow"
            self.assertTrue(os.access(extracted, os.X_OK))
            self.assertEqual(extracted.read_bytes(), b"executable fixture")

    def test_archive_rejects_symlinks_instead_of_collecting_external_files(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            app = Path(directory) / "Open SVPflow.app"
            app.mkdir()
            outside = Path(directory) / "private"
            outside.write_text("not part of the app")
            (app / "alias").symlink_to(outside)
            with self.assertRaisesRegex(ValueError, "must not contain symlinks"):
                package_release.archive_bundle(app, Path(directory) / "dist", "1.23.1")


class MaterialTests(unittest.TestCase):
    def test_invalid_cargo_record_cannot_be_silently_skipped(self) -> None:
        crate = root / "sample"
        dependency = {"reason": "compiler-artifact", "package_id": "registry+https://example.invalid#sample@1",
                      "manifest_path": str(crate / "Cargo.toml")}
        with self.assertRaisesRegex(ValueError, "reason"):
            notices.compiled_materials([dependency, {"reason": []}], {crate: {"LICENSE": b"example"}})

    def test_only_verified_compiled_packages_contribute_materials(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            crate = Path(directory) / "sample"
            dependency = {"reason": "compiler-artifact", "package_id": "registry+https://example.invalid#sample@1",
                          "manifest_path": str(crate / "Cargo.toml")}
            local = {"reason": "compiler-artifact", "package_id": "path+file:///engine"}
            records = [local, dependency, dependency, {"reason": "build-finished"}]
            packages = {crate: {"LICENSE": b"example"}, crate.parent / "other": {"LICENSE": b"unused"}}
            expected = {"crates/sample/LICENSE": b"example"}
            self.assertEqual(notices.compiled_materials(records, packages), expected)
            incomplete: list[dict[Path, dict[str, bytes]]] = [{}, {crate: {}}]
            for invalid in incomplete:
                with self.assertRaises(ValueError):
                    notices.compiled_materials(records, invalid)

    def test_metadata_identifies_changes_and_added_files_from_the_lock(self) -> None:
        lock: ChangeSet = {
            "repository": "https://example.invalid", "commit": "abc", "patches": {"a": "x", "b": "y"},
            "inputs": {"a": "v1", "c": "v1"}, "outputs": {"a": "v2", "b": "v2", "c": "v1"},
        }
        result = json_fields(notices.change_record(lock, "test", "1.2.3", ["sample"]))
        modified = {"a": {"original": "v1", "result": "v2"}}
        added = {"b": "v2"}
        authors = ["sample"]
        self.assertEqual(result["modified"], modified)
        self.assertEqual(result["added"], added)
        self.assertEqual(result["commit"], "abc")
        self.assertEqual(result["authors"], authors)


if __name__ == "__main__":
    unittest.main()
