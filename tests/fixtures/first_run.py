from pathlib import Path
import sys
from unittest.mock import patch

root = Path(sys.argv[1])
sys.path.insert(0, str(root / "player"))

import application
import dependencies
import policy


def check() -> None:
    if not policy.DEFAULT_SETTINGS:
        raise ValueError("Missing defaults")
    with patch.object(dependencies, "find_homebrew", return_value=root / "bin/brew"), patch.object(dependencies, "_run", return_value=str(root)):
        result = application.dispatch("check", {}, root / "state", root)
        if result.get("needs_dependencies") is not True or result.get("ready") is not False:
            raise ValueError(result)
        print("Install Dependencies")


check()
