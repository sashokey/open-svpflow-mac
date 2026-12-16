from email.message import Message
import hashlib
import io
from pathlib import Path
import subprocess
import sys
import tarfile
import tempfile
from typing import override
import unittest
from unittest.mock import patch
from urllib.response import addinfourl

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

from build_types import EngineLock, read_lock
import engine


class CargoFixture:
    def __init__(self, root: Path) -> None:
        self.env = {"CARGO_HOME": str(root)}
        self.cargo = root / "cargo"


def reject_process(*args: object, **kwargs: object) -> None:
    raise AssertionError(f"Started a subprocess before verifying inputs: {args}")


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


class EngineTests(unittest.TestCase):
    @override
    def setUp(self) -> None:
        self.assertTrue((ROOT / "dependencies.lock").is_file(), "Missing engine manifest")
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.cache = self.root / "cache"
        self.work = self.root / "work"
        self.source = b"one\ntwo\n"
        self.script = b"1s/^(.{3})$/[\\1]/\n2d\n"
        self.file = "crates/sample.rs"
        self.commit = "a" * 40
        self.data = self.archive()
        self.lock: EngineLock = {
            "materials": {},
            "repository": "https://github.com/Z1xus/open-svpflow",
            "commit": self.commit,
            "archive": {
                "url": "https://codeload.github.com/Z1xus/open-svpflow/tar.gz/" + self.commit,
                "sha256": digest(self.data)
            },
            "inputs": {self.file: digest(self.source)},
            "patches": {self.file: digest(self.script)},
            "resolved_patches": {self.file: digest(self.script)},
            "outputs": {self.file: digest(b"[one]\n")}
        }
        self.patch = self.root / "patches" / (self.file + ".sed")
        self.patch.parent.mkdir(parents=True)
        self.patch.write_bytes(self.script)
        self.cached = self.cache / (self.commit + ".tar.gz")
        self.cache.mkdir()
        self.cached.write_bytes(self.data)

    def archive(self) -> bytes:
        output = io.BytesIO()
        with tarfile.open(fileobj=output, mode="w:gz") as archive:
            item = tarfile.TarInfo("open-svpflow-" + self.commit + "/" + self.file)
            item.size = len(self.source)
            archive.addfile(item, io.BytesIO(self.source))
        return output.getvalue()

    def prepare(self) -> Path:
        return engine.materialize(self.root, self.lock, self.work, self.cache)

    def test_pinned_engine_has_no_unaccounted_changes(self) -> None:
        lock = read_lock(ROOT / "dependencies.lock")
        self.assertEqual(lock["repository"], "https://github.com/Z1xus/open-svpflow")
        self.assertRegex(lock["commit"], r"^[0-9a-f]{40}$")
        self.assertEqual(lock["archive"]["url"], "https://codeload.github.com/Z1xus/open-svpflow/tar.gz/" + lock["commit"])
        changed = {path for path, sha in lock["outputs"].items() if lock["inputs"].get(path) != sha}
        directory = ROOT / "patches"
        scripts = {str(p.relative_to(directory))[:-4] for p in directory.rglob("*.sed")}
        self.assertEqual(changed, lock["patches"].keys())
        self.assertEqual(lock["patches"].keys(), scripts)
        self.assertTrue(changed)
        for path, sha in lock["patches"].items():
            self.assertEqual(digest((ROOT / "patches" / (path + ".sed")).read_bytes()), sha, path)

    def test_cache_is_read_only_and_each_build_has_fresh_inputs(self) -> None:
        first = self.prepare()
        self.assertEqual((first / self.file).read_bytes(), b"[one]\n")
        (first / self.file).write_bytes(b"damaged")
        self.work = self.root / "second"
        self.assertEqual((self.prepare() / self.file).read_bytes(), b"[one]\n")
        self.assertEqual(self.cached.read_bytes(), self.data)

    def test_invalid_cached_archive_fails_before_extraction(self) -> None:
        self.cached.write_bytes(b"bad")
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            self.prepare()
        self.assertFalse((self.work / "source").exists())

    def test_download_reads_and_closes_urllib_stream(self) -> None:
        stream = io.BytesIO(self.data)

        def open_archive(url: str, *, timeout: float) -> addinfourl:
            return addinfourl(stream, Message(), url)

        with patch.object(engine, "urlopen", open_archive):
            data = engine.download(self.lock["archive"]["url"])
        self.assertEqual(data, self.data)
        self.assertTrue(stream.closed)

    def test_invalid_download_is_not_cached(self) -> None:
        def invalid_download(url: str) -> bytes:
            self.assertEqual(url, self.lock["archive"]["url"])
            return b"bad"

        self.cache = self.root / "empty"
        with patch.object(engine, "download", invalid_download), self.assertRaisesRegex(ValueError, "SHA-256"):
            self.prepare()
        self.assertFalse((self.cache / self.cached.name).exists())
        self.assertFalse((self.work / "source").exists())

    def test_bad_input_and_bad_script_stop_before_sed(self) -> None:
        for key, entries in (("inputs", self.lock["inputs"]), ("patches", self.lock["patches"])):
            with self.subTest(key=key):
                self.work = self.root / ("bad-" + key)
                corrupted = {self.file: "0" * 64}
                with patch.dict(entries, corrupted), patch.object(subprocess, "run", reject_process):
                    with self.assertRaisesRegex(ValueError, "SHA-256"):
                        self.prepare()

    def test_unexpected_sed_result_fails_before_compilation(self) -> None:
        self.lock["outputs"][self.file] = digest(b"wrong\n")
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            self.prepare()

    def test_nonfatal_compiler_diagnostic_stops_packaging(self) -> None:
        tree = self.prepare()
        output = (b'{"reason":"compiler-message","message":{"level":"warning","message":"strip failed"}}\n'
                  b'{"reason":"build-finished","success":true}\n')
        result = subprocess.CompletedProcess(["cargo"], 0, stdout=output)
        with patch.object(subprocess, "run", return_value=result), self.assertRaisesRegex(ValueError, "strip failed"):
            engine.compile_engine(tree, self.lock, self.work / "target", CargoFixture(self.work))

    def test_changed_output_cannot_be_compiled(self) -> None:
        tree = self.prepare()
        (tree / self.file).write_bytes(b"modified")
        with patch.object(subprocess, "run", reject_process), self.assertRaisesRegex(ValueError, "SHA-256"):
            engine.compile_engine(tree, self.lock, self.work / "target", CargoFixture(self.work))

    def test_reapplying_to_same_directory_fails(self) -> None:
        tree = self.prepare()
        with self.assertRaises(FileExistsError):
            self.prepare()
        self.assertEqual((tree / self.file).read_bytes(), b"[one]\n")

    def test_already_patched_files_are_not_valid_inputs(self) -> None:
        tree = self.prepare()
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            engine.transform(self.root, self.lock, tree, self.root / "another")

    def test_build_rejects_artifacts_in_source_directory(self) -> None:
        for args in ((ROOT / "build",), (self.work, "--cache", ROOT / "cache")):
            command: tuple[str | Path, ...] = (sys.executable, "-B", ROOT / "build.py", *args)
            result = subprocess.run(
                command,
                cwd=self.root, capture_output=True, text=True, timeout=5
            )
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("outside", result.stderr)
            self.assertFalse(self.work.exists())

    def test_moved_expression_is_derived_from_verified_input(self) -> None:
        data = b"1i\\\n@{crates/sample.rs:2} @{crates/sample.rs:1:0:2}\n1,2d\n"
        self.patch.write_bytes(data)
        self.lock["patches"][self.file] = digest(data)
        self.lock["resolved_patches"][self.file] = digest(data.replace(b"@{crates/sample.rs:2} @{crates/sample.rs:1:0:2}", b"two on"))
        self.lock["outputs"][self.file] = digest(b"two on\n")
        self.assertEqual((self.prepare() / self.file).read_bytes(), b"two on\n")

    def test_wrong_resolved_expression_stops_before_sed(self) -> None:
        self.lock["resolved_patches"][self.file] = "0" * 64
        with patch.object(subprocess, "run", reject_process):
            with self.assertRaisesRegex(ValueError, "SHA-256"):
                self.prepare()

    def test_native_test_fixture_uses_only_packaged_files_and_hidden_mpv(self) -> None:
        self.assertTrue((ROOT / "tests/check_launcher.py").is_file())
        import check_launcher
        bundle = self.root / "example.app/Contents"
        (bundle / "Resources/player").mkdir(parents=True)
        (bundle / "Frameworks").mkdir()
        (bundle / "Frameworks/example").write_bytes(b"fixture")
        env = check_launcher.prepare(bundle, self.work)
        self.assertEqual((self.work / "Frameworks/example").read_bytes(), b"fixture")
        self.assertTrue((self.work / "motion.y4m").read_bytes().startswith(b"YUV4MPEG2"))
        config = (Path(env["MPV_HOME"]) / "mpv.conf").read_text()
        self.assertIn("vo=null", config)
        self.assertIn("force-window=no", config)
        self.assertNotIn("loop-file=inf", config)
