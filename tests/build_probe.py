import os
from pathlib import Path
import shutil
import sys
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "scripts"))

import build
from check_tools import CheckTools
import engine
import registry


class LocalTools:
    def __init__(self, pins: object, work: Path, verify: bool) -> None:
        self.checks = CheckTools.at(Path(os.environ["OPEN_SVPFLOW_CHECKS"]))
        self.node = Path(os.environ["OPEN_SVPFLOW_NODE"])

    def prepare(self, cache: Path) -> None:
        pass


def assert_rejected(test: unittest.TestCase, root: Path, diagnostic: str) -> None:
    shutil.copyfile(ROOT / "dependencies.lock", root / "dependencies.lock")

    def unexpected(*args: object) -> None:
        test.fail(f"Build continued despite {diagnostic}")

    for mode in ([], ["--verify"]):
        args = ["build.py", str(root.parent / "output"), *mode]
        with (test.subTest(mode=mode), patch.object(sys, "argv", args), patch.object(build, "ROOT", root),
              patch.object(build, "Toolchain", LocalTools), patch.object(engine, "materialize", return_value=root),
              patch.object(registry, "fetch", unexpected), test.assertRaisesRegex(ValueError, diagnostic)):
            build.main()
