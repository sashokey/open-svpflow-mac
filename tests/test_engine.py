import hashlib
import io
import json
from pathlib import Path
import sys
import tarfile
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))


def digest(data):
    return hashlib.sha256(data).hexdigest()


class EngineTests(unittest.TestCase):
    def setUp(self):
        self.assertTrue((ROOT / "dependencies.lock").is_file(), "Missing engine manifest")
        import engine
        self.engine = engine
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
        self.lock = {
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

    def archive(self):
        output = io.BytesIO()
        with tarfile.open(fileobj=output, mode="w:gz") as archive:
            item = tarfile.TarInfo("open-svpflow-" + self.commit + "/" + self.file)
            item.size = len(self.source)
            archive.addfile(item, io.BytesIO(self.source))
        return output.getvalue()

    def prepare(self):
        return self.engine.materialize(self.root, self.lock, self.work, self.cache)

    def test_pinned_engine_has_no_unaccounted_changes(self):
        lock = json.loads((ROOT / "dependencies.lock").read_text())
        self.assertEqual(lock["repository"], "https://github.com/Z1xus/open-svpflow")
        self.assertRegex(lock["commit"], r"^[0-9a-f]{40}$")
        self.assertEqual(lock["archive"]["url"], "https://codeload.github.com/Z1xus/open-svpflow/tar.gz/" + lock["commit"])
        changed = {path for path, sha in lock["outputs"].items() if lock["inputs"].get(path) != sha}
        self.assertEqual(changed, set(lock["patches"]))
        self.assertEqual(set(lock["patches"]), {str(p.relative_to(ROOT / "patches"))[:-4] for p in (ROOT / "patches").rglob("*.sed")})
        self.assertTrue(changed)
        for path, sha in lock["patches"].items():
            self.assertEqual(digest((ROOT / "patches" / (path + ".sed")).read_bytes()), sha, path)

    def test_cache_is_read_only_and_each_build_has_fresh_inputs(self):
        first = self.prepare()
        self.assertEqual((first / self.file).read_bytes(), b"[one]\n")
        (first / self.file).write_bytes(b"damaged")
        self.work = self.root / "second"
        self.assertEqual((self.prepare() / self.file).read_bytes(), b"[one]\n")
        self.assertEqual(self.cached.read_bytes(), self.data)

    def test_invalid_cached_archive_fails_before_extraction(self):
        self.cached.write_bytes(b"bad")
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            self.prepare()
        self.assertFalse((self.work / "source").exists())

    def test_invalid_download_is_not_cached(self):
        self.cache = self.root / "empty"
        with patch.object(self.engine, "download", return_value=b"bad"), self.assertRaisesRegex(ValueError, "SHA-256"):
            self.prepare()
        self.assertFalse((self.cache / self.cached.name).exists())
        self.assertFalse((self.work / "source").exists())

    def test_bad_input_and_bad_script_stop_before_sed(self):
        for key in ("inputs", "patches"):
            with self.subTest(key=key):
                self.work = self.root / ("bad-" + key)
                with patch.dict(self.lock[key], {self.file: "0" * 64}), patch.object(self.engine.subprocess, "run") as run:
                    with self.assertRaisesRegex(ValueError, "SHA-256"):
                        self.prepare()
                    run.assert_not_called()

    def test_unexpected_sed_result_fails_before_compilation(self):
        self.lock["outputs"][self.file] = digest(b"wrong\n")
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            self.prepare()

    def test_changed_output_cannot_be_compiled(self):
        tree = self.prepare()
        (tree / self.file).write_bytes(b"modified")
        with patch.object(self.engine.subprocess, "run") as run, self.assertRaisesRegex(ValueError, "SHA-256"):
            self.engine.compile_engine(tree, self.lock, self.work / "target", None)
        run.assert_not_called()

    def test_reapplying_to_same_directory_fails(self):
        tree = self.prepare()
        with self.assertRaises(FileExistsError):
            self.prepare()
        self.assertEqual((tree / self.file).read_bytes(), b"[one]\n")

    def test_already_patched_files_are_not_valid_inputs(self):
        tree = self.prepare()
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            self.engine.transform(self.root, self.lock, tree, self.root / "another")

    def test_build_rejects_artifacts_in_source_directory(self):
        for args in ([ROOT / "build"], [self.work, "--cache", ROOT / "cache"]):
            result = self.engine.subprocess.run(
                [sys.executable, "-B", ROOT / "build.py", *args],
                cwd=self.root, capture_output=True, text=True, timeout=5
            )
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("outside", result.stderr)
            self.assertFalse(self.work.exists())

    def test_moved_expression_is_derived_from_verified_input(self):
        data = b"1i\\\n@{crates/sample.rs:2} @{crates/sample.rs:1:0:2}\n1,2d\n"
        self.patch.write_bytes(data)
        self.lock["patches"][self.file] = digest(data)
        self.lock["resolved_patches"][self.file] = digest(data.replace(b"@{crates/sample.rs:2} @{crates/sample.rs:1:0:2}", b"two on"))
        self.lock["outputs"][self.file] = digest(b"two on\n")
        self.assertEqual((self.prepare() / self.file).read_bytes(), b"two on\n")

    def test_wrong_resolved_expression_stops_before_sed(self):
        self.lock["resolved_patches"][self.file] = "0" * 64
        with patch.object(self.engine.subprocess, "run") as process:
            with self.assertRaisesRegex(ValueError, "SHA-256"):
                self.prepare()
            process.assert_not_called()

    def test_native_test_fixture_uses_only_packaged_files_and_hidden_mpv(self):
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
