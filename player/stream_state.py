from dataclasses import dataclass, field, replace
from enum import Enum, auto
from pathlib import Path
from uuid import uuid4

from stream_process import prepare_watch_later, track_metadata, watch_later_file, write_watch_later


class PlaybackPhase(Enum):
    BUFFERING = auto()
    OPENING = auto()
    PLAYING = auto()
    PAUSED = auto()


@dataclass
class StreamMovie:
    path: str
    queue: list[str] = field(default_factory=list)
    audio: int | str = "auto"
    subtitle: int | str = "auto"
    external_subtitles: tuple[str, ...] = ()
    requested_subtitle: str | None = None
    viewer_position: float | None = None
    metadata: dict = field(default_factory=dict)
    profile: dict = field(default_factory=dict)
    display_match: dict | None = None
    transcode_audio: bool = False

    @classmethod
    def from_files(cls, files):
        path, *queue = files
        return cls(path, queue)

    def with_track(self, action, value):
        if action == "add-subtitle":
            paths = self.external_subtitles
            if value not in paths:
                paths += (value,)
            return replace(self, external_subtitles=paths, subtitle="auto", requested_subtitle=value)
        if action == "subtitle":
            return replace(self, subtitle=value, requested_subtitle=None)
        return replace(self, audio=value, transcode_audio=False)

    def read_tracks(self, properties):
        self.metadata = track_metadata(properties, Path(self.path).name)
        for kind, name, option in (("audio", "audio", "aid"), ("sub", "subtitle", "sid")):
            selected = next((track["id"] for track in self.metadata["tracks"]
                             if track["type"] == kind and track["selected"]), None)
            if selected is None:
                configured = properties.get("options/" + option)
                if configured is False or configured == "no":
                    selected = "no"
            if selected is not None:
                setattr(self, name, selected)

    def update_paused_tracks(self, action, value):
        if action == "add-subtitle":
            return
        kind = "audio" if action == "audio" else "sub"
        for track in self.metadata.get("tracks", []):
            if track["type"] == kind:
                track["selected"] = track["id"] == value


class StreamQueue:
    def __init__(self):
        self.pending = []

    def question(self):
        if not self.pending:
            return {}
        ask_id, files = self.pending[0]
        return {"status": "ask", "files": files, "ask_id": ask_id}

    def acknowledge(self, ask_id):
        if self.pending and self.pending[0][0] == ask_id:
            self.pending.pop(0)

    def apply(self, request, current, candidate, replace_movies):
        action, files, ask_id = request["action"], request["files"], request["ask_id"]
        if ask_id is not None:
            if candidate is not None and candidate.ask_id == ask_id:
                raise RuntimeError("The selected movie is still being prepared.")
            if not self.pending or self.pending[0][0] != ask_id:
                return False
            _, files = self.pending[0]
        if action == "auto":
            action = request["preference"]
        if action == "ask":
            self.pending.append((uuid4().hex, files))
        if action == "append":
            current.queue.extend(files)
            if candidate is not None and candidate.start is None:
                candidate.movie.queue.extend(files)
        if action == "replace" and files:
            replace_movies(files, ask_id=ask_id)
        elif ask_id is not None:
            self.acknowledge(ask_id)
        return True


class ResumeStore:
    def __init__(self, preferences):
        self.preferences = preferences

    def save(self, output, complete=False, *, destination=None):
        movie = output.movie
        complete = complete or output.completed
        if complete or movie.viewer_position is not None:
            write_watch_later(self.preferences if destination is None else destination,
                              movie.path, movie.viewer_position, movie.audio, movie.subtitle, complete=complete)

    def prepare(self, movie, start, directory, current, completed):
        preferences = self.preferences if start is None else dict(self.preferences, resume=False)
        private = prepare_watch_later(preferences, movie.path, directory)
        if current is not None and preferences.get("resume", True):
            original = watch_later_file(preferences, current.movie.path)
            if original is not None and original == watch_later_file(preferences, movie.path):
                self.save(current, completed(), destination=private)
        return private
