import hashlib
import io
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tarfile
import tempfile
from typing import override
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

from build_types import CrateMaterials, SourceInputs, read_lock


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


class BuildInputs(unittest.TestCase):
    @override
    def setUp(self) -> None:
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()

    def test_build_rejects_warnings_before_importing_project_modules(self) -> None:
        shutil.copyfile(ROOT / "build.py", self.root / "build.py")
        shutil.copytree(ROOT / "scripts", self.root / "scripts")
        with (self.root / "scripts/build_app.py").open("a") as source:
            source.write('\nimport warnings\nwarnings.warn("build probe", DeprecationWarning)\n')
        result = subprocess.run(
            [sys.executable, "-B", "build.py", "--help"], cwd=self.root,
            env={"PATH": os.defpath}, capture_output=True, text=True, timeout=10,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("DeprecationWarning: build probe", result.stderr)

    def test_verification_rejects_warnings_in_python_tests_and_their_children(self) -> None:
        from toolchain import build_environment

        env = build_environment(self.root, self.root / "rust")
        probe = self.root / "test_probe.py"
        probe.write_text("""
import unittest
import warnings

class Probe(unittest.TestCase):
    def test_warning(self) -> None:
        warnings.warn("verification probe", DeprecationWarning)
""")
        for args in (["-m", "unittest", "discover"], ["-c", 'import warnings; warnings.warn("verification probe", DeprecationWarning)']):
            with self.subTest(args=args):
                result = subprocess.run([sys.executable, "-B", *args], cwd=self.root, env=env,
                                        capture_output=True, text=True, timeout=10)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("DeprecationWarning: verification probe", result.stderr)

    def test_locked_compiler_rejects_replaced_binary_and_search_path(self) -> None:
        from toolchain import executable
        binary = self.root / "compiler"
        binary.write_bytes(b"fixture")
        binary.chmod(0o755)
        pin = sha(b"fixture")
        self.assertEqual(executable(binary, pin), binary)
        binary.write_bytes(b"other")
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            executable(binary, pin)
        with patch.dict(os.environ, PATH=str(self.root)), self.assertRaisesRegex(ValueError, "SHA-256"):
            executable("compiler", pin)

    def test_sdk_digest_covers_files_and_links(self) -> None:
        from toolchain import tree_digest
        sdk = self.root / "sdk"
        sdk.mkdir()
        header = sdk / "types.h"
        header.write_bytes(b"first")
        original = tree_digest(sdk)
        header.write_bytes(b"other")
        self.assertNotEqual(tree_digest(sdk), original)
        header.write_bytes(b"first")
        self.assertEqual(tree_digest(sdk), original)
        (sdk / "link").symlink_to(header.name)
        self.assertNotEqual(tree_digest(sdk), original)

    def test_subprocesses_ignore_toolchain_and_linker_overrides(self) -> None:
        from toolchain import build_environment
        overrides = ("CARGO_HOME", "RUSTC", "RUSTFLAGS", "RUSTC_WRAPPER", "SDKROOT", "TOOLCHAINS",
                     "DEVELOPER_DIR", "CC", "CFLAGS", "LIBRARY_PATH", "SWIFT_EXEC", "PATH",
                     "DYLD_LIBRARY_PATH", "CARGO_TARGET_AARCH64_APPLE_DARWIN_LINKER")
        untrusted = {key: "/untrusted" for key in overrides}
        with patch.dict(os.environ, untrusted):
            env = build_environment(self.root, self.root / "rust")
        self.assertTrue(all("/untrusted" not in env.get(key, "") for key in overrides))
        self.assertEqual(Path(env["CARGO_HOME"]), self.root / "cargo")
        self.assertEqual(Path(env["RUSTC"]), self.root / "rust/bin/rustc")
        self.assertEqual(Path(env["DYLD_FALLBACK_LIBRARY_PATH"]), self.root / "rust/lib")

    def test_archive_rejects_escape_and_links_even_outside_selected_inputs(self) -> None:
        import engine
        for name, kind in [("../unpacked", tarfile.REGTYPE), ("unexpected", tarfile.SYMTYPE),
                           ("/absolute", tarfile.REGTYPE), ("hard", tarfile.LNKTYPE)]:
            data = io.BytesIO()
            with tarfile.open(fileobj=data, mode="w:gz") as archive:
                item = tarfile.TarInfo("open-svpflow-rev/" + name if not name.startswith("/") else name)
                item.type = kind
                archive.addfile(item)
            with self.subTest(name=name), self.assertRaises(ValueError):
                engine.extract(data.getvalue(), {"commit": "rev", "inputs": {}, "materials": {}}, self.root / "source")
        self.assertFalse((self.root / "unpacked").exists())

    def test_build_inputs_exclude_preassembled_materials(self) -> None:
        lock = read_lock(ROOT / "dependencies.lock")
        self.assertFalse((ROOT / "LICENSE").exists())
        self.assertFalse((ROOT / "NOTICE").exists())
        self.assertRegex(lock["materials"]["LICENSE"], "^[0-9a-f]{64}$")
        self.assertEqual(lock["resolved_patches"].keys(), lock["patches"].keys())
        self.assertEqual(lock["outputs"].keys() - lock["inputs"].keys(),
                         lock["patches"].keys() - lock["inputs"].keys())
        self.assertIn("Cargo.lock", lock["inputs"])
        self.assertIn("sdk", lock["tools"])
        self.assertTrue(lock["registry"])

    def test_external_engine_material_is_checked_separately(self) -> None:
        import engine
        data = io.BytesIO()
        with tarfile.open(fileobj=data, mode="w:gz") as archive:
            item = tarfile.TarInfo("open-svpflow-rev/LICENSE")
            item.size = 3
            archive.addfile(item, io.BytesIO(b"abc"))
        source = self.root / "source"
        lock: SourceInputs = {"commit": "rev", "inputs": {}, "materials": {"LICENSE": sha(b"xyz")}}
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            engine.extract(data.getvalue(), lock, source)
        lock["materials"]["LICENSE"] = sha(b"abc")
        engine.extract(data.getvalue(), lock, source)
        self.assertEqual((self.root / "materials/LICENSE").read_bytes(), b"abc")
        self.assertFalse((source / "LICENSE").exists())


class RegistryTests(unittest.TestCase):
    @override
    def setUp(self) -> None:
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.folder = self.root / "sample-1.0.0"
        self.folder.mkdir()
        self.archive = self.root / "sample-1.0.0.crate"
        self.contents = {"Cargo.toml": b'[package]\nname = "sample"\nversion = "1.0.0"\n',
                         "src/lib.rs": b"fixture", "LICENSE": b"sample-data"}
        with tarfile.open(self.archive, mode="w:gz") as archive:
            for name, value in self.contents.items():
                target = self.folder / name
                target.parent.mkdir(exist_ok=True)
                target.write_bytes(value)
                archive.add(target, arcname=self.folder.name + "/" + name)
        self.pin: CrateMaterials = {"sha256": sha(self.archive.read_bytes()),
                                    "materials": {"LICENSE": sha(b"sample-data")}}

    def test_registry_rejects_malformed_cargo_package_name(self) -> None:
        from registry import verify_registry

        lock = read_lock(ROOT / "dependencies.lock")
        lock["registry"] = {}
        data = b'[[package]]\nname = 1\nversion = "1"\n'
        (self.root / "Cargo.lock").write_bytes(data)
        lock["inputs"]["Cargo.lock"] = sha(data)
        with self.assertRaisesRegex(ValueError, "name"):
            verify_registry(self.root, lock, self.root)

    def test_verified_materials_are_from_the_pinned_crate(self) -> None:
        from registry import verify_package
        result = verify_package(self.archive, self.folder, self.pin)
        expected = {"LICENSE": b"sample-data"}
        self.assertEqual(result, expected)

    def test_modified_archive_is_rejected(self) -> None:
        from registry import verify_package
        self.archive.write_bytes(self.archive.read_bytes() + b"bad")
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            verify_package(self.archive, self.folder, self.pin)

    def test_altered_source_or_material_stops_packaging(self) -> None:
        from registry import verify_package
        for name in self.contents:
            with self.subTest(name=name):
                path = self.folder / name
                path.write_bytes(b"other")
                with self.assertRaises(ValueError):
                    verify_package(self.archive, self.folder, self.pin)
                path.write_bytes(self.contents[name])
        (self.folder / "src/extra.rs").write_text("extra")
        with self.assertRaises(ValueError):
            verify_package(self.archive, self.folder, self.pin)
