import json
from pathlib import Path
import sys

from lifecycle_inputs import read_json, record, request, respond, strings


playback = Path(sys.argv[3], "playback.json")
if sys.argv[1] == "open":
    paths = strings(request()["files"])
    movie = Path(paths[0])
    response: dict[str, object] = {
        "status": "started", "after_start": movie.stem, "playback": {"title": movie.name},
    }
    playback.write_text(json.dumps(response))
else:
    response = record(read_json(playback))
respond({"ok": True, **response})
