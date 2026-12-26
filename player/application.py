from __future__ import annotations

import argparse
import contextlib
from collections.abc import Sequence
import json
from pathlib import Path
import sys

import session


def request_input() -> dict[str, object]:
    text: str = sys.stdin.read(session.MAX_MESSAGE + 1)
    if len(text.encode("utf-8")) > session.MAX_MESSAGE:
        raise ValueError("The application request exceeds its size limit")
    if not text.strip():
        return {}
    value: object = json.loads(text)
    return session.require_object(value, "The application request must be an object")


def fields(value: dict[str, object], allowed: Sequence[str]) -> None:
    if not set(value) <= set(allowed):
        raise ValueError("Unknown application request fields")


def dispatch(command: str, value: dict[str, object], state_dir: Path, bundle_root: Path, *,
             output: contextlib.ExitStack | None = None) -> dict[str, object]:
    if command == "open":
        fields(value, ("files", "action", "ask_id"))
        with contextlib.ExitStack() as immediate:
            return session.open_files(
                state_dir, bundle_root, value.get("files", []), value.get("action", "auto"), value.get("ask_id"),
                output=immediate if output is None else output,
            )
    if command == "status":
        fields(value, ())
        return session.status(state_dir, output=output)
    if command == "check":
        from dependencies import inspect_environment
        fields(value, ())
        return dict(inspect_environment(bundle_root), ok=True)
    from settings_api import describe_settings, load_document, save_document
    if command == "describe":
        fields(value, ())
        return {"ok": True, "description": describe_settings()}
    if command == "settings-get":
        fields(value, ())
        return {"ok": True, "document": load_document(state_dir / "settings.json")}
    if command == "settings-save":
        fields(value, ("document",))
        if "document" not in value:
            raise ValueError("A settings document is required")
        return {"ok": True, "document": save_document(state_dir / "settings.json", value["document"])}
    raise ValueError("Unsupported application request")


class ApplicationOptions:
    command: str
    state_dir: Path
    bundle_root: Path


def main(arguments: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Open SVPflow application backend")
    parser.add_argument("command", choices=("describe", "settings-get", "settings-save", "check", "open", "status"))
    parser.add_argument("--state-dir", type=Path, required=True)
    parser.add_argument("--bundle-root", type=Path, required=True)
    options = parser.parse_args(arguments, namespace=ApplicationOptions())
    try:
        with contextlib.ExitStack() as pending:
            state_dir = session.private_directory(options.state_dir)
            result = dispatch(options.command, request_input(), state_dir, options.bundle_root.resolve(), output=pending)
            output = pending.pop_all()
    except (OSError, ValueError, RuntimeError, TimeoutError, ImportError) as error:
        from settings_api import InvalidSetting

        output = contextlib.ExitStack()
        result = {"ok": False, "status": "error", "message": str(error)[:4096]}
        if isinstance(error, InvalidSetting):
            result["field"] = error.field
    with output:
        sys.stdout.write(json.dumps(result, ensure_ascii=False, allow_nan=False) + "\n")
        sys.stdout.flush()
    return 0 if result.get("ok") else 1


if __name__ == "__main__":
    raise SystemExit(main())
