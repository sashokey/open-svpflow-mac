from pathlib import Path
import sys

from lifecycle_inputs import respond


if sys.argv[1] == "open":
    state = Path(sys.argv[sys.argv.index("--state-dir") + 1])
    (state / "opened-with.json").write_bytes((state / "settings.json").read_bytes())
    respond({"ok": True, "status": "idle"})
else:
    source = Path(Path(__file__).with_name("backend-path").read_text())
    if not source.is_absolute() or not (source / "application.py").is_file():
        raise ValueError("Missing application backend")
    sys.path.insert(0, str(source))
    import application

    raise SystemExit(application.main())
