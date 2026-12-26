from pathlib import Path
import sys

from lifecycle_inputs import playback_rate, read_json, record, request, respond, strings, text


command = sys.argv[1]
state = Path(sys.argv[3])
questions = strings(read_json(state / "questions.json"))
answers = state / "answers"
pending = questions[len(answers.read_text().splitlines()):]
value = request()
if command == "settings-save":
    document = record(value["document"])
    if playback_rate(document):
        respond({"ok": True, "document": document})
    else:
        respond({"ok": False, "message": "Invalid target frame rate"})
else:
    if command == "open" and pending and value.get("ask_id") == pending[0]:
        rejection = state / "reject-once"
        if rejection.is_file():
            message = rejection.read_text()
            rejection.unlink()
            respond({"ok": False, "status": "error", "message": message})
            raise SystemExit(1)
        with answers.open("a") as stream:
            stream.write(text(value["action"]) + ":" + pending.pop(0) + "\n")
    if pending:
        respond({"ok": True, "status": "ask", "ask_id": pending[0], "files": ["/fixture/" + pending[0] + ".mkv"]})
    else:
        respond({"ok": True, "status": "idle"})
