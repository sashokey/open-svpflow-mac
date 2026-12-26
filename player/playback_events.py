from __future__ import annotations

from collections.abc import Callable, Iterator
from contextlib import contextmanager
import json
import os
from pathlib import Path
import re
import stat
from uuid import uuid4


def _timestamp(path: Path) -> int | None:
    try:
        info = path.lstat()
    except OSError:
        return None
    if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid():
        return None
    return info.st_mtime_ns


def _entries(directory: Path) -> list[tuple[int, Path]]:
    legacy = directory / "event.json"
    if _timestamp(legacy) is not None:
        try:
            legacy.rename(directory / ("pending-" + uuid4().hex + ".json"))
        except FileNotFoundError:
            pass
    entries = []
    for path in directory.iterdir():
        if re.fullmatch(r"(?:event|pending)-[0-9a-f]{32}\.json", path.name):
            timestamp = _timestamp(path)
            if timestamp is not None:
                entries.append((timestamp, path))
    return sorted(entries)


def _read(path: Path, read: Callable[[Path], dict[str, object]]) -> dict[str, object] | None:
    try:
        event = read(path)
        json.dumps(event, ensure_ascii=False, allow_nan=False).encode("utf-8")
    except (OSError, ValueError, RecursionError):
        return None
    identifier = event.get("failure_id")
    if event.get("ok") is not False or event.get("status") != "error":
        return None
    if type(identifier) is not str or not identifier or type(event.get("message")) is not str:
        return None
    if "file_title" in event and type(event["file_title"]) is not str:
        return None
    if "rate_error" in event and type(event["rate_error"]) is not bool:
        return None
    if path.name.startswith("event-"):
        owner, _, attempt = identifier.rpartition("-")
        if owner != path.stem.removeprefix("event-") or not re.fullmatch("[0-9]+", attempt):
            return None
    return event


def for_session(directory: Path, identity: object, read: Callable[[Path], dict[str, object]]) -> dict[str, object] | None:
    if type(identity) is not str or not re.fullmatch("[0-9a-f]{32}", identity):
        return None
    event = _read(directory / ("event-" + identity + ".json"), read)
    return dict(event, recorded=True) if event else None


@contextmanager
def delivery(directory: Path, read: Callable[[Path], dict[str, object]], result: dict[str, object], *,
             current: object, idle: bool) -> Iterator[dict[str, object]]:
    identifier = result.get("failure_id")
    previous = result.get("ok") is True and result.get("status") in ("started", "queued")
    if identifier is not None or previous or idle:
        for _, path in _entries(directory):
            if previous and type(current) is str and path.name == "event-" + current + ".json":
                continue
            event = _read(path, read)
            if event is None or identifier is not None and event["failure_id"] != identifier:
                continue
            yield dict(result, previous_failure=event) if previous else event
            path.unlink()
            return
    if identifier is not None and result.get("recorded") is True:
        yield {"ok": True, "status": "idle"}
    else:
        yield result
