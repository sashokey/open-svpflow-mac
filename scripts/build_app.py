from pathlib import Path
import subprocess


def generate_icons(source: str | Path, output: str | Path, *, magick: Path, env: dict[str, str]) -> Path:
    output = Path(output)
    output.mkdir(parents=True, exist_ok=False)
    iconset = output / "OpenSVPflow.iconset"
    iconset.mkdir()
    renderer = dict(env, MAGICK_CONFIGURE_PATH=str(magick.parents[1] / "etc/ImageMagick-7"))

    def render(asset: str, target: Path, *options: str) -> None:
        subprocess.run([magick, "-regard-warnings", "-background", "none", f"MSVG:{Path(source) / 'assets' / asset}",
                        *options, target], env=renderer, check=True, timeout=30)

    for size in (16, 32, 128, 256, 512):
        for scale in (1, 2):
            name = "icon_" + str(size) + "x" + str(size) + ("@2x" if scale == 2 else "") + ".png"
            pixels = str(size * scale)
            render("AppIcon.svg", iconset / name, "-resize", pixels + "x" + pixels)
    subprocess.run(["/usr/bin/iconutil", "--convert", "icns", "--output", str(output / "OpenSVPflow.icns"), str(iconset)], env=env, check=True, timeout=30)
    render("StatusIcon.svg", output / "StatusIconTemplate.png", "-units", "PixelsPerInch", "-density", "144")
    return output


def build_executable(source: str | Path, scratch: str | Path, *, env: dict[str, str] | None = None) -> Path:
    command = ["/usr/bin/xcrun", "swift", "build", "--package-path", str(Path(source) / "macos"), "--scratch-path", str(scratch), "--disable-sandbox", "-c", "release", "-debug-info-format", "none", "--arch", "arm64"]
    subprocess.run(command, env=env, check=True, timeout=600)
    result = subprocess.run(command + ["--show-bin-path"], env=env, check=True, capture_output=True, text=True, timeout=30)
    return Path(result.stdout.strip()) / "OpenSVPflow"


def sign_bundle(app: str | Path, *, env: dict[str, str] | None = None) -> None:
    contents = Path(app) / "Contents"
    for relative in ("Frameworks/libsvpflow1_vs.dylib", "Frameworks/libsvpflow2_vs.dylib", "MacOS/OpenSVPflow", "."):
        path = Path(app) if relative == "." else contents / relative
        subprocess.run(["/usr/bin/codesign", "--force", "--sign", "-", "--timestamp=none", str(path)], env=env, check=True, timeout=30)
    subprocess.run(["/usr/bin/codesign", "--verify", "--deep", "--strict", str(app)], env=env, check=True, timeout=30)
