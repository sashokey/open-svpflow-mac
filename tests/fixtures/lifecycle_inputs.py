import json
from pathlib import Path
import sys


def text(value: object) -> str:
    if not isinstance(value, str):
        raise ValueError("Expected text in lifecycle fixture")
    return value


def strings(value: object) -> list[str]:
    if type(value) is not list:
        raise ValueError("Expected a list in lifecycle fixture")
    items: list[object] = value
    return [text(item) for item in items]


def record(value: object) -> dict[str, object]:
    if type(value) is not dict:
        raise ValueError("Expected an object in lifecycle fixture")
    items: dict[object, object] = value
    return {text(key): item for key, item in items.items()}


def request() -> dict[str, object]:
    value: object = json.load(sys.stdin)
    return record(value)


def read_json(path: Path) -> object:
    value: object = json.loads(path.read_text())
    return value


def playback_rate(document: dict[str, object]) -> str:
    return text(record(document["playback"])["fps"])


def respond(response: dict[str, object]) -> None:
    print(json.dumps(response))
