from pathlib import Path
import sys

from lifecycle_inputs import read_json, request, respond, strings, text


state = Path(sys.argv[3])
questions = strings(read_json(state / "questions.json"))
answers = state / "answers"
value = request()
if sys.argv[1] == "open":
    with answers.open("a") as stream:
        stream.write(text(value["action"]) + ":" + text(value.get("ask_id", "missing")) + "\n")
position = len(answers.read_text().splitlines())
if position < len(questions):
    key = questions[position]
    result: dict[str, object] = {"ok": True, "status": "ask", "files": ["/fixture/same.mkv"]}
    if key != "missing":
        result["ask_id"] = key.removeprefix("stale:")
    if key.startswith("stale:"):
        result["stale_ask"] = True
    respond(result)
else:
    respond({"ok": True, "status": "idle"})
