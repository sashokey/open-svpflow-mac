from pathlib import Path
import plistlib
import re
import shutil
import zipfile

PAYLOAD = (
    "player/playback.lua",
    "player/playback_quality.lua",
    "player/playlist.lua",
    "player/launch.py",
    "player/graph.vpy",
    "player/settings.json",
    "player/policy.py",
    "player/svp_engine.py",
    "player/compat.lua",
    "player/settings_api.py",
    "player/application.py",
    "player/session.py",
    "player/playback_events.py",
    "player/dependencies.py",
    "player/dependency_probe.lua",
    "player/install-homebrew.command",
    "player/install-dependencies.command",
)
PLUGINS = ("libsvpflow1_vs.dylib", "libsvpflow2_vs.dylib")
LOCALIZATIONS = ("en", "zh-Hans", "hi", "es", "ar", "fr", "bn", "pt-PT", "id", "ur", "ru", "de", "ja")
APP_NAME = "Open SVPflow.app"


def validate_version(version: str) -> None:
    if not re.fullmatch(r"1\.[1-9][0-9]*\.[1-9][0-9]*", version):
        raise ValueError("Invalid release version. Expected 1.R.B with positive R and B.")


def assemble_bundle(source: str | Path, library: str | Path, executable: str | Path, icons: str | Path,
                    output: str | Path, version: str, materials: dict[str, bytes]) -> Path:
    validate_version(version)
    files = [(Path(source) / name, "Resources/" + name) for name in PAYLOAD]
    files += [(Path(library) / name, "Frameworks/" + name) for name in PLUGINS]
    files += [(Path(icons) / name, "Resources/" + name) for name in ("OpenSVPflow.icns", "StatusIconTemplate.png")]
    for locale in LOCALIZATIONS:
        directory = Path(source) / "macos/Localizations" / (locale + ".lproj")
        if directory.is_symlink():
            raise ValueError("Symlinked localization input: " + locale)
        files.append((directory / "Localizable.strings", "Resources/" + directory.name + "/Localizable.strings"))
    files += [(Path(executable), "MacOS/OpenSVPflow")]
    for path, name in files:
        if path.is_symlink():
            raise ValueError("Symlinked package input: " + name)
        if not path.is_file():
            raise FileNotFoundError("Missing package input: " + name)
    required = {"open-svpflow/LICENSE", "open-svpflow/changes.json", "rust/COPYRIGHT-library.html"}
    if not required <= materials.keys() or not any(name.startswith("crates/") for name in materials):
        raise ValueError("Incomplete dependency materials")
    for name, content in materials.items():
        path = Path(name)
        if path.is_absolute() or ".." in path.parts or path.as_posix() != name or not content:
            raise ValueError(f"Invalid dependency material: {name}")
    app = Path(output) / APP_NAME
    app.mkdir(parents=True, exist_ok=False)
    contents = app / "Contents"
    for origin, relative in files:
        destination = contents / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(origin, destination)
        destination.chmod(0o755 if relative == "MacOS/OpenSVPflow" else 0o644)
    for name, content in materials.items():
        path = contents / "Resources/ThirdParty" / name
        path.parent.mkdir(parents=True, exist_ok=True)
        with path.open("xb") as file:
            file.write(content)
    metadata = {
        "CFBundleDevelopmentRegion": "en",
        "CFBundleLocalizations": list(LOCALIZATIONS),
        "CFBundleDisplayName": "Open SVPflow",
        "CFBundleName": "Open SVPflow",
        "CFBundleIdentifier": "org.opensvpflow.mac",
        "CFBundleExecutable": "OpenSVPflow",
        "CFBundlePackageType": "APPL",
        "CFBundleInfoDictionaryVersion": "6.0",
        "CFBundleShortVersionString": version,
        "CFBundleVersion": version,
        "OpenSVPflowReleaseVersion": version,
        "CFBundleIconFile": "OpenSVPflow.icns",
        "LSMinimumSystemVersion": "26.0",
        "NSHighResolutionCapable": True,
        "NSPrincipalClass": "NSApplication",
        "CFBundleDocumentTypes": [{
            "CFBundleTypeName": "Video",
            "CFBundleTypeRole": "Viewer",
            "LSHandlerRank": "Alternate",
            "LSItemContentTypes": ["public.movie", "public.audiovisual-content", "org.matroska.mkv", "org.webmproject.webm"],
            "CFBundleTypeExtensions": ["mkv", "mp4", "mov", "m4v", "avi", "webm", "m2ts", "ts", "mpg", "mpeg", "wmv", "flv", "mxf", "vob"],
        }],
    }
    (contents / "Info.plist").write_bytes(plistlib.dumps(metadata, sort_keys=True))
    return app


def archive_bundle(app: str | Path, output: str | Path, version: str) -> Path:
    validate_version(version)
    app = Path(app)
    if app.name != APP_NAME or app.is_symlink() or not app.is_dir():
        raise ValueError("A complete application bundle is required")
    files = []
    for path in sorted(app.rglob("*")):
        if path.is_symlink():
            raise ValueError("Application bundles must not contain symlinks")
        if path.is_file():
            files.append(path)
    output = Path(output)
    output.mkdir(parents=True, exist_ok=True)
    destination = output / ("open-svpflow-" + version + "-arm64.zip")
    with zipfile.ZipFile(destination, "x", compression=zipfile.ZIP_DEFLATED) as archive:
        for path in files:
            member = zipfile.ZipInfo(app.name + "/" + path.relative_to(app).as_posix())
            member.create_system = 3
            member.external_attr = (0o100000 | (path.stat().st_mode & 0o777)) << 16
            member.compress_type = zipfile.ZIP_DEFLATED
            archive.writestr(member, path.read_bytes())
    return destination
