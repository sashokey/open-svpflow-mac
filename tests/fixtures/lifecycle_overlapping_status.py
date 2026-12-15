from pathlib import Path
import sys
import time

from lifecycle_inputs import respond


first = Path(sys.argv[3]) / "first"
second = first.with_name("second")
if first.exists():
    second.touch()
    respond({"ok": True, "status": "idle"})
else:
    first.touch()
    deadline = time.monotonic() + 3
    while not second.exists() and time.monotonic() < deadline:
        time.sleep(0.01)
    respond({"ok": False, "status": "error", "failure_id": "consumed",
             "message": "Display refresh rate is unavailable."})
    raise SystemExit(1)
