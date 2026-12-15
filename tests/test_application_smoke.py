import sys
import smoke_application as module
from pathlib import Path
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "player"))


class ApplicationSmokeTests(unittest.TestCase):
    def test_playlist_rejects_non_string_filenames(self) -> None:
        class InvalidPlayer:
            def get(self, name: str, default: object = None) -> object:
                return [{"filename": 42}]

        with self.assertRaisesRegex(ValueError, "filename"):
            module.playlist(InvalidPlayer())

    def test_headless_fixture_uses_external_mpv_configuration(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            files, configuration = module.make_fixtures(Path(directory))
            self.assertEqual(len(files), 3)
            self.assertTrue(all(path.is_file() for path in files))
            self.assertIn("ü", files[1].name)
            text = (configuration / "mpv.conf").read_text()
            self.assertIn("vo=null\n", text)
            self.assertIn("ao=null\n", text)
            self.assertIn("force-window=no\n", text)
            self.assertIn("macos-app-activation-policy=prohibited\n", text)
            self.assertIn("loop-file=inf\n", text)
            self.assertIn("load-scripts=no\n", text)
            self.assertIn("ytdl=no\n", text)
            self.assertEqual(files[0].read_bytes().splitlines()[0], b"YUV4MPEG2 W320 H192 F24:1 Ip A1:1 C420jpeg")

    def test_bundle_resolution_rejects_loose_distribution(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            with self.assertRaisesRegex(ValueError, "application bundle"):
                module.bundle_resources(Path(directory))

    def test_playlist_verifies_file_identity_and_order_with_path_aliases(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            files, _ = module.make_fixtures(root)
            alias = root / "alias"
            alias.symlink_to(root, target_is_directory=True)
            class Client:
                def get(self, name: str, default: object = None) -> list[dict[str, str]]:
                    return [{"filename": str(alias / path.name)} for path in files]

            client = Client()
            module.assert_playlist(client, files)
            with self.assertRaises(AssertionError):
                module.assert_playlist(client, list(reversed(files)))


if __name__ == "__main__":
    unittest.main()
