import sys

from lifecycle_inputs import respond


assert sys.argv[1] == "check"
respond({"ok": True, "ready": False, "needs_dependencies": True, "message": "Offline"})
