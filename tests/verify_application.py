import hashlib
import json
import argparse
import os
from pathlib import Path
import plistlib
import re
import subprocess


def command(*arguments):
    result = subprocess.run(arguments, capture_output=True, text=True, timeout=30)
    if result.returncode:
        raise RuntimeError(result.stderr or result.stdout)
    return result.stdout, result.stderr


def verify_dependencies(resources, version):
    root = Path(__file__).resolve().parents[1]
    lock = json.loads((root / "dependencies.lock").read_text())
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
    changes = json.loads((folder / record).read_text())
    assert changes["commit"] == lock["commit"] and changes["repository"] == lock["repository"]
    assert changes["version"] == version and changes["modified_by"] and changes["authors"]
    assert changes["added"] == {p: v for p, v in lock["outputs"].items() if p not in lock["inputs"]}
    assert changes["modified"] == {
        p: {"original": lock["inputs"][p], "result": v}
        for p, v in lock["outputs"].items() if p in lock["inputs"] and v != lock["inputs"][p]
    }


def verify(app):
    app = Path(app)
    assert app.name == "Open SVPflow.app"
    contents = app / "Contents"
    metadata = plistlib.loads((contents / "Info.plist").read_bytes())
    assert metadata["LSMinimumSystemVersion"] == "26.0"
    assert metadata["CFBundleExecutable"] == "OpenSVPflow"
    assert set(metadata["CFBundleLocalizations"]) == {"en", "zh-Hans", "hi", "es", "ar", "fr", "bn", "pt-PT", "id", "ur", "ru", "de", "ja"}
    label = metadata["OpenSVPflowReleaseVersion"]
    version = metadata["CFBundleShortVersionString"]
    build = metadata["CFBundleVersion"]
    assert re.fullmatch(r"1\.[1-9][0-9]*\.[1-9][0-9]*", version), version
    assert version == build == label, (version, build, label)
    expected_version = (Path(__file__).resolve().parents[1] / "macos/VERSION").read_text(encoding="utf-8").strip()
    verify_dependencies(contents / "Resources", version)
    assert version == expected_version, "The bundle must match the version configured in macos/VERSION"
    for locale in metadata["CFBundleLocalizations"]:
        localization = contents / "Resources" / (locale + ".lproj")
        command("/usr/bin/plutil", "-lint", "--", str(localization / "Localizable.strings"))
        assert not (localization / "InfoPlist.strings").exists(), locale
    assert os.access(contents / "MacOS/OpenSVPflow", os.X_OK), "The extracted application executable lost its execute permission"
    assert not (contents / "Helpers").exists(), "The application bundles a separate helper"
    usage_descriptions = {key for key in metadata if key.startswith("NS") and key.endswith("UsageDescription")}
    assert not usage_descriptions, usage_descriptions
    for name in ("OpenSVPflow.icns", "StatusIconTemplate.png", "player/application.py", "player/settings_api.py", "player/session.py", "player/launch.py", "player/dependencies.py", "player/compat.lua", "player/graph.vpy", "player/playback.lua", "player/playback_quality.lua"):
        assert (contents / "Resources" / name).is_file(), name
    for relative in ("MacOS/OpenSVPflow", "Frameworks/libsvpflow1_vs.dylib", "Frameworks/libsvpflow2_vs.dylib"):
        path = contents / relative
        arch, _ = command("/usr/bin/lipo", "-archs", str(path))
        assert arch.strip() == "arm64", (relative, arch)
        _, signature = command("/usr/bin/codesign", "-d", "-vv", str(path))
        assert "Signature=adhoc" in signature, relative
        command("/usr/bin/codesign", "--verify", "--strict", str(path))
        entitlements, _ = command("/usr/bin/codesign", "-d", "--entitlements", ":-", str(path))
        assert not entitlements.strip() or not plistlib.loads(entitlements.encode()), relative
        assert b"/Users/" not in path.read_bytes(), "Private user path in " + relative
    command("/usr/bin/codesign", "--verify", "--deep", "--strict", str(app))
    for path in app.rglob("*"):
        assert not path.is_symlink(), path
        assert path.name not in ("mpv", "python", "python3", "libvsscript.dylib", "__pycache__", ".DS_Store"), path
        if path.suffix in (".py", ".vpy", ".lua", ".json", ".md", ".command", ".strings"):
            assert b"/Users/" not in path.read_bytes(), "Private user path in " + str(path.relative_to(app))
    print("PASS: ARM64 application, ad-hoc component signatures, no entitlements or bundled external runtimes, required resources and private-path scan")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--package", type=Path, required=True)
    verify(parser.parse_args().package)


if __name__ == "__main__":
    main()
