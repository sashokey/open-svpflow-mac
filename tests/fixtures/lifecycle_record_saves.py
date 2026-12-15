from pathlib import Path
import sys

from lifecycle_inputs import playback_rate, read_json, record, request, respond


assert sys.argv[1] == "settings-save"
document = record(request()["document"])
state = Path(sys.argv[3])
with (state / "saves").open("a") as log:
    log.write(playback_rate(document) + "\n")
failure = state / "failure.json"
if failure.exists():
    respond(record(read_json(failure)))
else:
    respond({"ok": True, "document": document})
