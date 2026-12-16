import hashlib
import io
import os
from pathlib import Path
import stat
import sys
import tarfile
import tempfile
from typing import override
import unittest
from unittest.mock import patch
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))


class ToolTests(unittest.TestCase):
    def test_shader_tool_version_and_extracted_files_must_match(self) -> None:
        import check_tools

        archive = self.root / "webgpu.tgz"
        with tarfile.open(archive, "w:gz") as package:
            for name in ("package.json", "dist/darwin-universal/dawn.node", "build/postinstall.js"):
                item = tarfile.TarInfo("package/" + name)
                data = b'{"name":"webgpu","version":"0.0.0"}'
                item.size = len(data)
                package.addfile(item, io.BytesIO(data))
        target = self.root / "wgsl"
        with self.assertRaisesRegex(ValueError, "version"):
            check_tools.install_shader_checker(archive, target, "0.6.2")
        self.assertFalse((target / "build/postinstall.js").exists())

    @override
    def setUp(self) -> None:
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name).resolve()
        self.cache = self.root / "cache"

    def test_build_uses_only_pinned_node_and_icon_tools(self) -> None:
        from build_types import read_lock
        pins = read_lock(Path(__file__).resolve().parents[1] / "dependencies.lock")["tools"]
        self.assertNotIn("/opt/homebrew/bin/magick", pins["executables"])
        for name in ("node", "magick"):
            with self.subTest(name=name):
                self.assertIn(pins["versions"][name], pins["distribution"][name]["url"])

    def test_icon_tool_extracts_only_the_binary_and_renderer_configuration(self) -> None:
        import check_tools

        archive = self.root / "tool.tar.xz"
        paths = {"bin/magick", "etc/ImageMagick-7/colors.xml", "etc/ImageMagick-7/delegates.xml",
                 "etc/ImageMagick-7/policy.xml"}
        with tarfile.open(archive, "w:xz") as package:
            for name in sorted(paths | {"bin/extra"}):
                item = tarfile.TarInfo("tool/" + name)
                item.mode = 0o755
                item.size = 3
                package.addfile(item, io.BytesIO(b"abc"))
        output = self.root / "icons"
        binary = check_tools.install_magick(archive, output)
        self.assertEqual(binary, output / "bin/magick")
        installed = {p.relative_to(output).as_posix() for p in output.rglob("*") if p.is_file()}
        self.assertEqual(installed, paths)

    def test_build_can_prepare_missing_rust_from_local_archives(self) -> None:
        from build_types import Archive
        from toolchain import locate_rust

        downloads = self.root / "archives"
        downloads.mkdir()
        archives: dict[str, Archive] = {}
        for component in ("cargo", "rustc", "rust-std"):
            file = downloads / (component + ".tar.xz")
            folder = "rust-std-aarch64-apple-darwin" if component == "rust-std" else component
            with tarfile.open(file, "w:xz") as archive:
                item = tarfile.TarInfo(f"{component}/{folder}/bin/{component}")
                item.mode = 0o755
                item.size = 3
                archive.addfile(item, io.BytesIO(b"abc"))
            archives[component] = {"url": "https://example.invalid/" + file.name,
                                   "sha256": hashlib.sha256(file.read_bytes()).hexdigest()}
        digest = hashlib.sha256(b"abc").hexdigest()
        with patch.dict(os.environ, PATH=str(self.root)):
            rust = locate_rust(self.root, downloads, digest, archives)
        self.assertEqual((rust / "bin/rustc").read_bytes(), b"abc")
        self.assertTrue(os.access(rust / "bin/cargo", os.X_OK))

    def test_verified_existing_rust_is_reused_and_substitution_is_rejected(self) -> None:
        from toolchain import locate_rust

        binary = self.root / "bin/rustc"
        binary.parent.mkdir()
        binary.write_bytes(b"rust")
        binary.chmod(0o755)
        digest = hashlib.sha256(b"rust").hexdigest()
        with patch.dict(os.environ, PATH=str(binary.parent)):
            self.assertEqual(locate_rust(self.root, self.cache, digest, {}), self.root)
            binary.write_bytes(b"other")
            with self.assertRaisesRegex(ValueError, "SHA-256"):
                locate_rust(self.root, self.cache, digest, {})

    def test_download_and_cache_both_require_the_pin(self) -> None:
        from check_tools import cached_archive

        url = "https://example.invalid/check.tar.gz"
        digest = hashlib.sha256(b"archive").hexdigest()
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            cached_archive(self.cache, url, digest, lambda _: b"bad")
        file = cached_archive(self.cache, url, digest, lambda _: b"archive")
        self.assertEqual(cached_archive(self.cache, url, digest, lambda _: b"bad"), file)
        file.write_bytes(b"other")
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            cached_archive(self.cache, url, digest, lambda _: b"archive")
        with self.assertRaises(ValueError):
            cached_archive(self.cache, "http://example.invalid/test", digest, lambda _: b"archive")

    def test_tar_rejects_bad_entries_even_outside_selected_prefix(self) -> None:
        from check_tools import unpack

        for name, kind in (("../escape", tarfile.REGTYPE), ("/absolute", tarfile.REGTYPE),
                           ("link", tarfile.SYMTYPE), ("hard", tarfile.LNKTYPE), ("file", tarfile.REGTYPE)):
            file = self.root / "input.tar"
            with tarfile.open(file, "w") as archive:
                archive.addfile(tarfile.TarInfo("file"))
                item = tarfile.TarInfo(name)
                item.type = kind
                archive.addfile(item)
            with self.subTest(entry=name), self.assertRaises(ValueError):
                unpack(file, self.root / "out", "selected/")
        self.assertFalse((self.root / "escape").exists())

    def test_wheel_rejects_escape_and_links(self) -> None:
        from check_tools import unpack

        file = self.root / "input.whl"
        for name, mode in (("../escape", stat.S_IFREG), ("link", stat.S_IFLNK)):
            with zipfile.ZipFile(file, "w") as wheel:
                item = zipfile.ZipInfo(name)
                item.external_attr = mode << 16
                wheel.writestr(item, "content")
            with self.subTest(entry=name), self.assertRaises(ValueError):
                unpack(file, self.root / "out")
        self.assertFalse((self.root / "escape").exists())

    def test_reuse_rejects_modified_installed_analyzer(self) -> None:
        import toolchain

        checks = self.root / "checks"
        checks.mkdir()
        module = checks / "checker.py"
        module.write_bytes(b"original")
        digest = toolchain.tree_digest(checks)
        module.write_bytes(b"changed")
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            toolchain.verify_checks(self.root, digest)

    def test_wrong_version_fails_even_with_a_valid_executable(self) -> None:
        from check_tools import check_version

        with self.assertRaisesRegex(ValueError, "version"):
            check_version(["/bin/echo", "tool 1.12.30"], "1.12.3", {})
