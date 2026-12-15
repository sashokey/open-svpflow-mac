import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from smoke_mpv import write_video


def prepare(contents: Path, fixture: Path) -> dict[str, str]:
    fixture.mkdir(parents=True, exist_ok=True)
    for name in ("Resources", "Frameworks"):
        shutil.copytree(contents / name, fixture / name)
    movie = fixture / "motion.y4m"
    write_video(movie)
    config = fixture / "mpv"
    config.mkdir()
    (config / "mpv.conf").write_text(
        "vo=null\nao=null\nforce-window=no\nmacos-app-activation-policy=prohibited\n"
        "loop-file=4\nload-scripts=no\nytdl=no\nsave-position-on-quit=no\n"
    )
    return dict(os.environ, MPV_HOME=str(config), XDG_CONFIG_HOME=str(fixture),
                OPEN_SVPFLOW_FIXTURE=str(fixture))


def main() -> None:
    app = Path(sys.argv[1])
    package = Path(__file__).resolve().parents[1] / "macos"
    with tempfile.TemporaryDirectory() as directory:
        env = prepare(app / "Contents", Path(directory))
        subprocess.run(["xcrun", "swift", "test", "--disable-sandbox", "-c", "release",
                        "--package-path", package, "--scratch-path", app.parent / "swift-tests"],
                       env=env, check=True)


if __name__ == "__main__":
    main()
