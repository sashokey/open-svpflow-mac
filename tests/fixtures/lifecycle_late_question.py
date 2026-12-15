from pathlib import Path
import sys
import time

from lifecycle_inputs import request, respond, strings, text


state = Path(sys.argv[3])
value = request()
action = text(value["action"])
with (state / "actions").open("a") as log:
    log.write(action + "\n")
if action == "auto":
    deadline = time.monotonic() + 5
    while not (state / "release").exists() and time.monotonic() < deadline:
        time.sleep(0.01)
    response = (state / "response").read_text()
    if response == "ask":
        respond({"ok": True, "status": "ask", "ask_id": "pending", "files": strings(value["files"])})
    elif response == "mpv":
        respond({"ok": True, "status": "started", "after_start": "quit_app", "playback": {"title": "Movie"}})
    else:
        raise ValueError("Unknown open response")
else:
    respond({"ok": True, "status": "idle"})
