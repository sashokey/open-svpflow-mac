import argparse
import hashlib
import os
from pathlib import Path
import plistlib
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from build_types import fields, json_fields, read_lock, strings, text


class Options(argparse.Namespace):
    package: Path


def command(*arguments: str) -> tuple[str, str]:
    result = subprocess.run(arguments, capture_output=True, text=True, timeout=30)
    if result.returncode:
        raise RuntimeError(result.stderr or result.stdout)
    return result.stdout, result.stderr


def verify_dependencies(resources: Path, version: str) -> None:
    lock = read_lock(ROOT / "dependencies.lock")
    folder = resources / "ThirdParty"
    for name in ("NOTICE", "LICENSE", "CRATES.txt"):
        assert not (resources / name).exists()
    expected = {"rust/COPYRIGHT-library.html": lock["tools"]["rust_material"]}
    expected.update({"open-svpflow/" + name: sha for name, sha in lock["materials"].items()})
    for key, package in lock["registry"].items():
        for name, sha in package["materials"].items():
            expected[f"crates/{key}/{name}"] = sha
    record = "open-svpflow/changes.json"
    files = {path.relative_to(folder).as_posix() for path in folder.rglob("*") if path.is_file()}
    assert files == set(expected) | {record}, files ^ (set(expected) | {record})
    for name, sha in expected.items():
        assert hashlib.sha256((folder / name).read_bytes()).hexdigest() == sha, name
    changes = json_fields((folder / record).read_bytes())
    assert changes["commit"] == lock["commit"] and changes["repository"] == lock["repository"]
    assert changes["version"] == version and text(changes["modified_by"], "modified_by")
    assert strings(changes["authors"], "authors")
    assert changes["added"] == {p: v for p, v in lock["outputs"].items() if p not in lock["inputs"]}
    assert changes["modified"] == {
        p: {"original": lock["inputs"][p], "result": v}
        for p, v in lock["outputs"].items() if p in lock["inputs"] and v != lock["inputs"][p]
    }


def verify(app: str | Path) -> None:
    app = Path(app)
    assert app.name == "Open SVPflow.app"
    contents = app / "Contents"
    raw: object = plistlib.loads((contents / "Info.plist").read_bytes())
    metadata = fields(raw, "Info.plist")
    assert metadata["LSMinimumSystemVersion"] == "26.0"
    assert metadata["CFBundleExecutable"] == "OpenSVPflow"
    locales = strings(metadata["CFBundleLocalizations"], "CFBundleLocalizations")
    assert set(locales) == {"en", "zh-Hans", "hi", "es", "ar", "fr", "bn", "pt-PT", "id", "ur", "ru", "de", "ja"}
    label = metadata["OpenSVPflowReleaseVersion"]
    version = text(metadata["CFBundleShortVersionString"], "CFBundleShortVersionString")
    build = metadata["CFBundleVersion"]
    assert re.fullmatch(r"1\.[1-9][0-9]*\.[1-9][0-9]*", version), version
    assert version == build == label, (version, build, label)
    expected_version = (ROOT / "macos/VERSION").read_text(encoding="utf-8").strip()
    verify_dependencies(contents / "Resources", version)
    assert version == expected_version, "The bundle must match the version configured in macos/VERSION"
    for locale in locales:
        localization = contents / "Resources" / (locale + ".lproj")
        command("/usr/bin/plutil", "-lint", "--", str(localization / "Localizable.strings"))
        assert not (localization / "InfoPlist.strings").exists(), locale
    assert os.access(contents / "MacOS/OpenSVPflow", os.X_OK), "The extracted application executable lost its execute permission"
    assert not (contents / "Helpers").exists(), "The application bundles a separate helper"
    usage_descriptions = {key for key in metadata if key.startswith("NS") and key.endswith("UsageDescription")}
    assert not usage_descriptions, usage_descriptions
    for name in ("OpenSVPflow.icns", "StatusIconTemplate.png", "player/application.py", "player/settings_api.py", "player/session.py", "player/playback_events.py", "player/launch.py", "player/dependencies.py", "player/compat.lua", "player/graph.vpy", "player/playback.lua", "player/playback_quality.lua", "player/playlist.lua"):
        assert (contents / "Resources" / name).is_file(), name
    for relative in ("MacOS/OpenSVPflow", "Frameworks/libsvpflow1_vs.dylib", "Frameworks/libsvpflow2_vs.dylib"):
        path = contents / relative
        arch, _ = command("/usr/bin/lipo", "-archs", str(path))
        assert arch.strip() == "arm64", (relative, arch)
        _, signature = command("/usr/bin/codesign", "-d", "-vv", str(path))
        assert "Signature=adhoc" in signature, relative
        command("/usr/bin/codesign", "--verify", "--strict", str(path))
        entitlements, _ = command("/usr/bin/codesign", "-d", "--entitlements", ":-", str(path))
        if entitlements.strip():
            privileges: object = plistlib.loads(entitlements.encode())
            assert not fields(privileges, "entitlements"), relative
        binary = path.read_bytes()
        assert b"/Users/" not in binary, "Private user path in " + relative
        if path.suffix == ".dylib":
            assert b"open-svpflow: " not in binary, "GPU diagnostics in " + relative
    command("/usr/bin/codesign", "--verify", "--deep", "--strict", str(app))
    for path in app.rglob("*"):
        assert not path.is_symlink(), path
        assert path.name not in ("mpv", "python", "python3", "libvsscript.dylib", "__pycache__", ".DS_Store"), path
        if path.suffix in (".py", ".vpy", ".lua", ".json", ".md", ".command", ".strings"):
            assert b"/Users/" not in path.read_bytes(), "Private user path in " + str(path.relative_to(app))
    print("PASS: ARM64 application, ad-hoc component signatures, no entitlements or bundled external runtimes, required resources and private-path scan")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--package", type=Path, required=True)
    verify(parser.parse_args(namespace=Options()).package)


if __name__ == "__main__":
    main()
