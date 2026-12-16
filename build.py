import argparse
from pathlib import Path
import subprocess
import sys
import tempfile
import warnings

if __name__ == "__main__":
    warnings.simplefilter("error")

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / "scripts"))

from build_app import build_executable, generate_icons, sign_bundle
from build_types import BuildLock, read_lock
from check_lua import check_lua
from check_opencl import check_opencl
from check_python import check_python
from check_rust import check_rust
from check_scripts import check_scripts
from check_wgsl import check_wgsl
import engine
import notices
import registry
from package_release import APP_NAME, assemble_bundle
from toolchain import Toolchain


class Options(argparse.Namespace):
    work: Path
    cache: Path | None
    verify: bool


def build_launcher(tree: Path, lock: BuildLock, records: list[dict[str, object]], tools: Toolchain) -> Path:
    work = tools.work
    packages = registry.verify_registry(tree, lock, work / "cargo")
    version = (ROOT / "macos/VERSION").read_text().strip()
    materials = notices.collect(work, lock, tools, records, packages, APP_NAME, version)
    tools.check_apple()
    executable = build_executable(ROOT, work / "swift", env=tools.env)
    tools.check_render_tools()
    icons = generate_icons(ROOT, work / "icons", magick=tools.magick, env=tools.env)
    app = assemble_bundle(ROOT, work / "target/release", executable, icons, work, version, materials)
    sign_bundle(app, env=tools.env)
    return app


def verify_release(tree: Path, lock: BuildLock, tools: Toolchain, app: Path, temp: str, cache: Path) -> None:
    work = tools.work
    target = work / "target"
    tests = ROOT / "tests"
    libraries = target / "release"
    python = Path("/opt/homebrew/opt/vapoursynth/libexec/bin/python")
    env = dict(tools.env, TMPDIR=temp, OPEN_SVPFLOW_PLUGINS=str(libraries),
               OPEN_SVPFLOW_ENGINE=str(tree), OPEN_SVPFLOW_CHECKS=str(work / "checks"),
               OPEN_SVPFLOW_NODE=str(tools.node))

    def run(*command: str | Path) -> None:
        subprocess.run(command, cwd=work, env=env, check=True)

    def test(name: str, *args: str | Path) -> None:
        run(python, "-B", "-Werror", tests / name, *args)

    test("verify_application.py", "--package", app)
    run(sys.executable, "-B", "-Werror", tests / "check_patch_workflow.py", cache / (lock["commit"] + ".tar.gz"))
    engine.verified_tree(tree, lock["outputs"])
    tools.check_rust()
    registry.verify_registry(tree, lock, work / "cargo")
    subprocess.run([tools.cargo, "test", "--workspace", "--locked", "--offline", "--target-dir", target],
                   cwd=tree, env=engine.cargo_environment(tree, tools), check=True)
    run(tools.node, "--test", tests / "webgpu.test.mjs")
    test("check_launcher.py", app)
    run(python, "-B", "-Werror", "-m", "unittest", "discover", "-s", tests)
    test("smoke_capi.py", "--plugin-dir", libraries)
    test("smoke_plugins.py", "--plugin-dir", app / "Contents/Frameworks")
    test("smoke_application.py", "--package", app)
    test("smoke_mpv.py", "--package", app / "Contents/Resources")
    engine.verified_tree(tree, lock["outputs"])


def main() -> None:
    parser = argparse.ArgumentParser(description="Build Open SVPflow for Apple Silicon from pinned sources.")
    parser.add_argument("work", type=Path, help="New directory outside the project for sources and build products")
    parser.add_argument("--cache", type=Path, help="External directory for verified upstream archives")
    parser.add_argument("--verify", action="store_true", help="Run engine, launcher and headless playback tests")
    args = parser.parse_args(namespace=Options())
    work = args.work.resolve()
    cache = args.cache.resolve() if args.cache else work / "archives"
    if work.is_relative_to(ROOT) or cache.is_relative_to(ROOT):
        parser.error("Choose build and cache directories outside the project")
    lock = read_lock(ROOT / "dependencies.lock")
    tools = Toolchain(lock["tools"], work, args.verify)
    tree = engine.materialize(ROOT, lock, work, cache)
    tools.prepare(cache)
    check_python(ROOT, tools.checks)
    check_lua(ROOT, tools.checks)
    check_scripts(ROOT, tree, tools.checks)
    source = work / "source"
    engine.verified_tree(source, lock["inputs"])
    engine.verified_tree(tree, lock["outputs"])
    check_wgsl(source, tree, tools.node, tools.checks.wgsl)
    check_opencl(source, tree)
    registry.fetch(tree, tools)
    tools.check_rust()
    tools.check_apple()
    registry.verify_registry(tree, lock, work / "cargo")
    check_rust(work / "source", tree, tools, lock)
    registry.verify_registry(tree, lock, work / "cargo")
    records = engine.compile_engine(tree, lock, work / "target", tools)
    app = build_launcher(tree, lock, records, tools)
    if args.verify:
        with tempfile.TemporaryDirectory(prefix="osvp-test-", dir="/private/tmp") as temp:
            verify_release(tree, lock, tools, app, temp, cache)
    print(app)


if __name__ == "__main__":
    main()
