from __future__ import annotations

from collections.abc import Callable, Iterator
from contextlib import contextmanager
import json
import os
from pathlib import Path
import re
import stat
from typing import Literal, NamedTuple
from uuid import uuid4


class _Version(NamedTuple):
    modified: int
    device: int
    inode: int
    size: int


def _version(path: Path) -> _Version | None:
    info = path.lstat()
    if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid():
        return None
    return _Version(info.st_mtime_ns, info.st_dev, info.st_ino, info.st_size)


def _entries(directory: Path) -> list[tuple[_Version, Path]]:
    legacy = directory / "event.json"
    try:
        if _version(legacy) is not None:
            legacy.rename(directory / ("pending-" + uuid4().hex + ".json"))
    except OSError:
        pass
    entries = []
    for path in directory.iterdir():
        if re.fullmatch(r"(?:event|pending)-[0-9a-f]{32}\.json", path.name):
            try:
                version = _version(path)
            except OSError:
                continue
            if version is not None:
                entries.append((version, path))

    def order(entry: tuple[_Version, Path]) -> tuple[int, Path]:
        version, filename = entry
        return version.modified, filename

    return sorted(entries, key=order)


def _failure_fields(event: dict[str, object]) -> dict[str, object]:
    fields = ("ok", "status", "failure_id", "message", "file_title", "rate_error", "after_start")
    return {key: event[key] for key in fields if key in event}


def _validated(path: Path, event: dict[str, object]) -> dict[str, object] | None:
    try:
        json.dumps(event, ensure_ascii=False, allow_nan=False).encode("utf-8")
    except (ValueError, RecursionError):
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
    if "after_start" in event and event["after_start"] not in ("quit_app", "menu_bar", "keep_open"):
        return None
    if path.name.startswith("event-"):
        owner, _, attempt = identifier.rpartition("-")
        if owner != path.stem.removeprefix("event-") or not re.fullmatch("[0-9]{1,10}", attempt):
            return None
    return event


def _read(path: Path, read: Callable[[Path], dict[str, object]]) -> dict[str, object] | None:
    try:
        event = _validated(path, read(path))
        return _failure_fields(event) if event is not None else None
    except (OSError, ValueError, RecursionError):
        return None


def for_session(directory: Path, identity: object, read: Callable[[Path], dict[str, object]]) -> dict[str, object] | None:
    if type(identity) is not str or not re.fullmatch("[0-9a-f]{32}", identity):
        return None
    event = _read(directory / ("event-" + identity + ".json"), read)
    return dict(event, recorded=True) if event else None


class _Receipts:
    def __init__(self, guard: int, limit: int) -> None:
        self.guard = guard
        self.limit = limit
        data = os.pread(guard, limit + 1, 0)
        self.end = len(data)
        self.ids: dict[bytes, int] = {m.group(1): m.start() for m in re.finditer(rb"(?m)^\+([0-9a-f]{32}-[0-9]{1,10})\n", data)}

    def has(self, event: dict[str, object]) -> bool:
        return str(event["failure_id"]).encode() in self.ids

    def _write(self, record: bytes, offset: int) -> bool:
        try:
            return os.pwrite(self.guard, record, offset) == len(record)
        except OSError:
            return False

    def _reclaim(self) -> None:
        if not self.ids and 0 < self.end <= self.limit:
            try:
                os.ftruncate(self.guard, 0)
            except OSError:
                return
            self.end = 0

    def reserve(self, event: dict[str, object]) -> int | None:
        self._reclaim()
        record = b"\n?" + str(event["failure_id"]).encode() + b"\n"
        if self.end + len(record) > self.limit or not self._write(record, self.end):
            return None
        return self.end + 1

    def confirm(self, offset: int) -> bool:
        return self._write(b"+", offset)

    def discard(self, path: Path, version: _Version, event: dict[str, object]) -> None:
        try:
            if _version(path) != version:
                return
            path.unlink()
        except FileNotFoundError:
            return
        except OSError:
            if path.name.startswith("event-") and not self.has(event):
                offset = self.reserve(event)
                if offset is None or not self.confirm(offset):
                    event["recorded"] = False
            return
        if self.end and path.name.startswith("event-"):
            prefix = path.stem.removeprefix("event-").encode() + b"-"
            for key in list(self.ids):
                if key.startswith(prefix) and self._write(b"-", self.ids[key]):
                    del self.ids[key]
            self._reclaim()


def _prepare(path: Path, read: Callable[[Path], dict[str, object]], write: Callable[[Path, dict[str, object]], None],
             live: dict[str, object]) -> _Version | Literal["preserve", "skip"]:
    try:
        version = _version(path)
        if version is None:
            return "skip"
    except FileNotFoundError:
        return "skip"
    except OSError:
        return "preserve"
    try:
        try:
            saved = read(path)
        except (ValueError, RecursionError):
            saved = {}
        identifier = saved.get("failure_id")
        if type(identifier) is str and re.fullmatch("[0-9a-f]{32}-[0-9]{1,10}", identifier) and identifier != live["failure_id"]:
            return "skip"
        if _validated(path, saved) is None or _failure_fields(saved) != live:
            if _version(path) != version:
                return "preserve"
            write(path, live)
            version = _version(path)
            if version is None or read(path) != live:
                return "preserve"
    except (OSError, ValueError, RecursionError):
        return "preserve"
    return version


@contextmanager
def delivery(directory: Path, read: Callable[[Path], dict[str, object]], result: dict[str, object], *,
             current: object, idle: bool, write: Callable[[Path, dict[str, object]], None],
             guard: int, limit: int) -> Iterator[dict[str, object]]:
    receipts = _Receipts(guard, limit)
    if "failure_id" in result:
        if type(current) is not str or not re.fullmatch("[0-9a-f]{32}", current):
            yield {"ok": True, "status": "idle"}
            return
        path = directory / ("event-" + current + ".json")
        live = _validated(path, _failure_fields(result))
        if live is None:
            yield {"ok": True, "status": "idle"}
            return
        if result.get("recorded") is not True:
            yield live
            return
        state = "skip" if receipts.has(live) else _prepare(path, read, write, live)
        if state == "skip":
            yield {"ok": True, "status": "idle"}
            return
        if state == "preserve":
            offset = receipts.reserve(live)
            if offset is None:
                yield dict(live, recorded=False)
                return
            yield live
            if not receipts.confirm(offset):
                live["recorded"] = False
        else:
            yield live
            receipts.discard(path, state, live)
        return
    previous = result.get("ok") is True and result.get("status") in ("started", "queued")
    if previous or idle:
        for version, path in _entries(directory):
            if previous and type(current) is str and path.name == "event-" + current + ".json":
                continue
            event = _read(path, read)
            if event is None:
                continue
            if path.name.startswith("event-") and receipts.has(event):
                receipts.discard(path, version, event)
                continue
            yield dict(result, previous_failure=event) if previous else event
            receipts.discard(path, version, event)
            return
    yield result
