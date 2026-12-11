from dataclasses import dataclass, field, replace
from fractions import Fraction
from pathlib import Path
import contextlib
import json
import os
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import threading
import time
from uuid import uuid4

import session
from dependencies import inspect_environment, plugin_directory
from kodi import KodiClient
from launch import runtime_environment
from media_server import MediaServer
from policy import source_rate
from settings_api import MAX_STREAM_FPS, load_document, stream_profile
from stream_process import (StreamPipeline, prepare_watch_later, producer_command, require_graph_output,
                            track_metadata, watch_later_file, watch_later_preferences, write_watch_later)


FINAL_PLAYLIST_TIMEOUT = 12
PLAYLIST_START_TIMEOUT = 24
KODI_PLAYBACK_TIMEOUT = 15
KODI_START_TIMEOUT = 18
KODI_START_ERROR = "Kodi did not start playing the HLS stream. Check the Mac’s local network access."
INCOMPLETE_STREAM_ERROR = "mpv stopped before it could finish the HLS stream."
DISPLAY_REFRESH_ROUNDING_TOLERANCE = Fraction(1, 10000)


def control_request(value):
    action, parameter = value.get("action"), value.get("value")
    if action not in ("pause", "seek", "audio", "subtitle", "add-subtitle", "stop"):
        raise ValueError("Unsupported stream control")
    if set(value) - {"action", "value"}:
        raise ValueError("Unknown stream control fields")
    if action == "pause" and type(parameter) is not bool:
        raise ValueError("Invalid stream pause state")
    if action == "seek" and (type(parameter) not in (int, float) or not 0 <= parameter <= 1e9):
        raise ValueError("Invalid stream position")
    if action in ("audio", "subtitle"):
        if not (type(parameter) is int and parameter > 0 or action == "subtitle" and parameter == "no"):
            raise ValueError("Invalid stream track")
    if action == "add-subtitle":
        if type(parameter) is not str or len(parameter) > 4096 or any(ord(char) < 32 for char in parameter):
            raise ValueError("Invalid subtitle file")
        path = Path(parameter).expanduser().resolve()
        if not path.is_file():
            raise ValueError("Choose a readable subtitle file")
        parameter = str(path)
    return action, parameter


def connected(state_dir):
    try:
        record = session.read_json(state_dir / "stream-session.json")
        response = session.rpc(record, "ping", timeout=1)
        if response.get("pid") == record.get("pid"):
            return record
    except (TimeoutError, socket.timeout) as error:
        raise TimeoutError("The Kodi streaming session is busy; try again shortly.") from error
    except (OSError, ValueError):
        pass
    return None


def control(state_dir, value):
    control_request(value)
    record = connected(state_dir)
    if record is None:
        raise ValueError("Start a Kodi stream first.")
    return session.rpc(record, "control", value, timeout=12)


def open_files(state_dir, bundle_root, document, value, record):
    action, ask_id = value.get("action", "auto"), value.get("ask_id")
    if action not in ("auto", "append", "replace", "cancel") or ask_id is not None and (type(ask_id) is not str or action == "auto"):
        raise ValueError("Unsupported new-file action")
    files = [] if ask_id is not None or action == "cancel" else session.media_files(value.get("files", []))
    if not files and ask_id is None and action != "cancel":
        raise ValueError("Choose at least one movie")
    request = {"files": files, "action": action, "ask_id": ask_id, "preference": document["preferences"]["new_files"]}
    if record is not None:
        return session.rpc(record, "open", request, timeout=12)
    if not files:
        return {"ok": True, "status": "idle"}
    if not document["stream"]["kodi_host"]:
        raise ValueError("Enter the Kodi address in Settings before streaming.")
    runtime = inspect_environment(bundle_root)
    if not runtime.get("ready"):
        raise ValueError(runtime.get("message", "Playback dependencies are unavailable"))
    runtime = runtime["runtime"]
    watch_later = watch_later_preferences(runtime["mpv"], bundle_root)
    directory = Path(tempfile.mkdtemp(prefix="osvp-stream-", dir="/private/tmp"))
    record, child = {"socket": str(directory / "stream.sock"), "token": uuid4().hex}, None
    succeeded = False
    try:
        session.atomic_json(directory / "startup.json", {"token": record["token"], "state": str(state_dir),
                            "resources": str(bundle_root), "runtime": runtime,
                            "profile": document["stream"], "files": files, "watch_later": watch_later})
        child = subprocess.Popen([sys.executable, "-B", str(Path(__file__).resolve()), str(directory)],
                                 stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                 start_new_session=True)
        record["pid"] = child.pid
        deadline = time.monotonic() + 30
        while time.monotonic() < deadline:
            if child.poll() is not None:
                failure = stream_failure(state_dir)
                if failure is not None:
                    return failure
                raise RuntimeError("The Kodi stream stopped during startup.")
            try:
                result = session.rpc(record, "status", timeout=2)
            except (FileNotFoundError, ConnectionRefusedError):
                time.sleep(0.05)
                continue
            if not result["ok"]:
                return result
            if result.get("status") == "started":
                session.atomic_json(state_dir / "stream-session.json", record)
                succeeded = True
                return result
            time.sleep(0.08)
        raise TimeoutError("The Kodi stream did not start in time.")
    finally:
        if not succeeded:
            if child is not None:
                session.stop_process(child)
            shutil.rmtree(directory, ignore_errors=True)


def resolve_stream_display(kodi, profile):
    if not profile.get("match_kodi_display"):
        return profile, None
    try:
        mode = kodi.display_mode()
    except (RuntimeError, ValueError):
        return profile, {"status": "unavailable"}
    try:
        fps = source_rate(mode["fps"])
        if MAX_STREAM_FPS < fps <= MAX_STREAM_FPS + DISPLAY_REFRESH_ROUNDING_TOLERANCE:
            fps = MAX_STREAM_FPS
        matched = stream_profile({**profile, **mode, "fps": str(fps)})
    except ValueError:
        return profile, {"status": "unsupported"}
    return matched, {"status": "matched", "width": matched["width"], "height": matched["height"]}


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
        return replace(self, **{action: value})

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


@dataclass
class StreamOutput:
    movie: StreamMovie
    pipeline: StreamPipeline
    generation: str
    start: float | None = None
    ask_id: str | None = None
    deadline: float = field(default_factory=lambda: time.monotonic() + PLAYLIST_START_TIMEOUT)
    final_playlist_deadline: float | None = None
    completed: bool = False
    closed: bool = False
    urls: tuple[str, ...] = ()
    viewer_deadline: float | None = None
    next_probe: float = 0

    def playable(self, server):
        exited = self.pipeline.exited
        finished = exited and self.pipeline.finished
        duration, complete = server.playlist_status(self.generation)
        if exited and (not finished or not complete):
            now = time.monotonic()
            if finished and self.final_playlist_deadline is None:
                self.final_playlist_deadline = now + FINAL_PLAYLIST_TIMEOUT
            if finished and now < self.final_playlist_deadline:
                return False
            require_graph_output(self.pipeline.report, self.pipeline.rate)
            raise RuntimeError(INCOMPLETE_STREAM_ERROR)
        if duration >= 3 or (duration > 0 and finished and complete):
            return True
        if time.monotonic() > self.deadline or (finished and complete):
            require_graph_output(self.pipeline.report, self.pipeline.rate)
            raise RuntimeError("mpv did not prepare a playable HLS segment.")
        return False

    def confirm(self):
        require_graph_output(self.pipeline.report, self.pipeline.rate)
        properties = self.pipeline.player_properties()
        if properties is not None:
            self.movie.read_tracks(properties)
        if self.pipeline.exited and not self.pipeline.finished:
            raise RuntimeError(INCOMPLETE_STREAM_ERROR)

    def close(self, server):
        if self.closed:
            return
        server.finish_uploads(self.generation)
        self.pipeline.close()
        self.closed = True


class StreamSession:
    def __init__(self, directory, startup):
        self.directory = directory
        self.state = Path(startup["state"])
        self.resources = Path(startup["resources"])
        self.runtime = startup["runtime"]
        self.watch_later = startup.get("watch_later", {})
        self.environment = runtime_environment(self.runtime["vsscript"], config_root=directory / "configuration")
        self.environment["OPEN_SVPFLOW_GRAPH_DIR"] = str(directory)
        self.stop = threading.Event()
        self.pending = []
        self.sequence = 0
        self.current = None
        self.candidate = None
        self.candidate_error = None
        self.viewer_generation = None
        self.sleep_assertion = None
        self.urls = ()
        self.position = 0.0
        self.offset = 0.0
        self.ready = False
        self.viewer_seen = False
        self.missing_since = None
        self.paused = False
        profile = startup["profile"]
        self.kodi = KodiClient(profile["kodi_host"])
        movie = StreamMovie.from_files(startup["files"])
        movie.profile, movie.display_match = resolve_stream_display(self.kodi, profile)
        self.server = MediaServer(self.kodi.local_address, self.kodi.host)
        try:
            self.open_pipeline(None, movie)
        except (OSError, ValueError, RuntimeError):
            self.close()
            raise

    def save_watch_later(self, complete=False, *, preferences=None):
        movie = self.current.movie
        complete = complete or self.current.completed
        if complete or movie.viewer_position is not None:
            write_watch_later(self.watch_later if preferences is None else preferences,
                              movie.path, movie.viewer_position, movie.audio, movie.subtitle, complete=complete)

    def completed_movie(self):
        return (self.current.pipeline.finished and self.server.playlist_status(self.current.generation)[1] and
                self.reached_source_end())

    def prepare_resume(self, movie, start):
        preferences = self.watch_later if start is None else dict(self.watch_later, resume=False)
        private = prepare_watch_later(preferences, movie.path, self.directory / f"resume-{self.sequence}")
        if self.current is not None and preferences.get("resume", True):
            original = watch_later_file(preferences, self.current.movie.path)
            if original is not None and original == watch_later_file(preferences, movie.path):
                self.save_watch_later(self.completed_movie(), preferences=private)
        return private

    def start_producer(self, generation, movie, start, preferences):
        address = self.directory / f"p{self.sequence}.sock"
        report = self.directory / f"graph-{self.sequence}.json"
        settings = load_document(self.state / "settings.json")
        if self.current is not None and start is None:
            movie.profile, movie.display_match = resolve_stream_display(self.kodi, settings["stream"])
        upload_url = self.server.start(generation)
        argv = producer_command(self.runtime["mpv"], self.resources, plugin_directory(self.resources), settings,
                                movie.profile, address, movie.path, start, movie.audio, movie.subtitle,
                                movie.external_subtitles, attempt=self.sequence, watch_later=preferences,
                                upload_url=upload_url)
        environment = dict(self.environment, OPEN_SVPFLOW_SUBTITLE=movie.requested_subtitle or "")
        return StreamPipeline(argv, address, environment, movie.profile, report)

    def require_available(self):
        if self.candidate is not None:
            raise RuntimeError("A new stream is already being prepared. Try again shortly.")

    def open_pipeline(self, start, movie=None, *, ask_id=None):
        self.require_available()
        if movie is None:
            movie = replace(self.current.movie)
        self.sequence += 1
        generation = f"g{self.sequence}"
        preferences = self.prepare_resume(movie, start)
        try:
            pipeline = self.start_producer(generation, movie, start, preferences)
        except (OSError, ValueError, RuntimeError):
            self.server.retain(self.current.generation if self.current else None, self.viewer_generation)
            raise
        output = StreamOutput(movie, pipeline, generation, start, ask_id)
        if self.current is None:
            self.current = output
        else:
            self.candidate = output

    def open_on_kodi(self, output):
        output.confirm()
        if output is self.candidate and output.start is None:
            self.save_watch_later(self.completed_movie())
        urls = self.server.publish(output.generation)
        self.kodi.open(urls[0])
        output.urls = urls
        output.viewer_deadline = time.monotonic() + KODI_START_TIMEOUT

    def activate(self, output, *, stopping=False):
        if not stopping and (self.sleep_assertion is None or self.sleep_assertion.poll() is not None):
            self.sleep_assertion = subprocess.Popen(
                ["/usr/bin/caffeinate", "-i", "-w", str(os.getpid())],
                stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            )
        self.urls = output.urls
        self.offset = output.start if output.start is not None else output.movie.metadata.get("start", 0)
        self.position = self.offset
        self.paused = False
        self.ready = True
        self.viewer_seen = False
        self.missing_since = None
        self.kodi_error_since = None
        self.next_refresh = 0
        self.deadline = output.viewer_deadline

    def playback_offset(self, urls, deadline):
        player = self.kodi.player_for(urls, deadline=deadline)
        return self.kodi.playback(player, deadline=deadline) if player is not None else None

    def probe_candidate(self, output):
        now = time.monotonic()
        if now >= output.viewer_deadline:
            raise RuntimeError(KODI_START_ERROR)
        if now < output.next_probe:
            return None
        output.next_probe = now + 0.4
        try:
            return self.playback_offset(output.urls, min(output.next_probe, output.viewer_deadline))
        except RuntimeError:
            return None

    def restore_viewer(self):
        if self.paused or self.current.completed:
            return
        try:
            if self.kodi.player_for(self.urls) is not None:
                self.missing_since = None
                return
        except RuntimeError:
            pass
        self.ready = False
        self.paused = True
        self.current.close(self.server)
        self.release_sleep_assertion()

    def poll_candidate(self, *, stopping=False):
        output = self.candidate
        try:
            if not output.playable(self.server):
                return False
            if not output.urls:
                if stopping:
                    return False
                self.open_on_kodi(output)
            if stopping:
                output.next_probe = 0
            offset = self.probe_candidate(output)
            if offset is None:
                return True
            self.activate(output, stopping=stopping)
        except (OSError, RuntimeError, ValueError) as error:
            self.candidate = None
            output.close(self.server)
            self.server.retain(self.current.generation, self.viewer_generation)
            if output.urls:
                self.restore_viewer()
            self.report_candidate_error(error)
            return False
        previous = self.current
        self.current, self.candidate = output, None
        self.record_playback(offset)
        if output.ask_id is not None:
            self.pending.pop(0)
        previous.close(self.server)
        self.server.retain(output.generation, self.viewer_generation)
        return True

    def report_candidate_error(self, error):
        self.candidate_error = str(error)
        if self.current.completed:
            self.ready = False
            self.paused = True
            self.release_sleep_assertion()

    def poll(self):
        if self.stop.is_set():
            return
        if self.candidate is not None and self.poll_candidate():
            return
        if self.paused:
            return
        playable = self.current.playable(self.server)
        if not self.ready:
            if playable:
                self.open_on_kodi(self.current)
                self.activate(self.current)
            return
        if self.viewer_generation != self.current.generation and self.server.has_reader(self.current.generation):
            self.viewer_generation = self.current.generation
            if self.candidate is None:
                self.server.retain(self.viewer_generation)
            else:
                self.server.retain(self.viewer_generation, self.candidate.generation)
        if self.refresh_playback() is False:
            self.handle_missing_viewer()
        if not self.viewer_seen and time.monotonic() > self.deadline:
            raise RuntimeError(KODI_START_ERROR)

    def refresh_playback(self, force=False):
        if not self.ready or not self.urls or not force and time.monotonic() < self.next_refresh:
            return
        self.next_refresh = time.monotonic() + 0.4
        try:
            offset = self.playback_offset(self.urls, self.next_refresh)
        except RuntimeError as error:
            if self.viewer_seen:
                self.handle_kodi_error(error)
            return
        self.kodi_error_since = None
        if offset is not None:
            self.record_playback(offset)
            return True
        if self.viewer_seen and self.candidate is None:
            if self.missing_since is None:
                self.missing_since = time.monotonic()
            return False
        return None

    def record_playback(self, offset):
        self.viewer_seen = True
        self.missing_since = None
        duration = self.source_duration()
        timestamp = self.offset + offset
        self.position = min(duration, timestamp) if duration else timestamp
        self.current.movie.viewer_position = self.position
        self.server.update_position(self.current.generation, offset)

    def handle_missing_viewer(self):
        if time.monotonic() - self.missing_since < 1.5:
            return
        finished = self.current.pipeline.finished
        if finished and not self.server.playlist_status(self.current.generation)[1]:
            return
        self.current.completed = finished and self.reached_source_end()
        if self.current.completed and self.current.movie.queue:
            try:
                self.save_watch_later()
                self.replace_movies(self.current.movie.queue)
            except (OSError, ValueError, RuntimeError) as error:
                self.report_candidate_error(error)
        else:
            self.save_watch_later()
            self.stop.set()

    def handle_kodi_error(self, error):
        now = time.monotonic()
        if self.kodi_error_since is None:
            self.kodi_error_since = now
        elif now - self.kodi_error_since >= KODI_PLAYBACK_TIMEOUT:
            self.stop.set()
            self.save_watch_later()
            raise RuntimeError(f"Kodi did not report playback for {KODI_PLAYBACK_TIMEOUT} seconds. "
                               "Check its network connection and remote control settings.") from error

    def source_duration(self):
        duration = self.current.movie.metadata.get("duration") or 0
        if not duration and self.current.pipeline.finished:
            duration = self.offset + self.server.playlist_status(self.current.generation)[0]
        return duration

    def reached_source_end(self):
        duration = self.source_duration()
        return self.viewer_seen and duration > 0 and self.position >= duration - 3

    def status(self):
        if self.candidate_error is not None:
            message, self.candidate_error = self.candidate_error, None
            return {"ok": False, "status": "error", "message": message}
        self.refresh_playback()
        return self.snapshot()

    def snapshot(self):
        duration = self.source_duration()
        response = self.kodi.response_ms
        movie = self.current.movie
        playback = {"title": movie.metadata.get("title") or Path(movie.path).name,
                    "position": min(self.position, duration) if duration else self.position,
                    "paused": self.paused, "duration": duration, "tracks": movie.metadata.get("tracks", []),
                    "target_fps": float(self.current.pipeline.rate),
                    "connection": {"reachable": response is not None, "response_ms": response,
                                   "sent_mbps": self.server.delivery_mbps(self.current.generation)}}
        if movie.display_match is not None:
            playback["display_match"] = movie.display_match
        status = "started" if self.viewer_seen and self.candidate is None else "starting"
        result = {"ok": True, "status": status, "after_start": "keep_open", "output": "hls", "playback": playback}
        if self.pending and self.candidate is None:
            result.update(status="ask", files=self.pending[0][1], ask_id=self.pending[0][0])
        return result

    def request_open(self, request):
        action, files, ask_id = request["action"], request["files"], request["ask_id"]
        if ask_id is not None:
            if self.candidate is not None and self.candidate.ask_id == ask_id:
                raise RuntimeError("The selected movie is still being prepared.")
            if not self.pending or self.pending[0][0] != ask_id:
                return dict(self.snapshot(), stale_ask=True)
            _, files = self.pending[0]
        if action == "auto":
            action = request["preference"]
        if action == "ask":
            self.pending.append((uuid4().hex, files))
        if action == "append":
            self.current.movie.queue.extend(files)
            if self.candidate is not None and self.candidate.start is None:
                self.candidate.movie.queue.extend(files)
        if action == "replace" and files:
            self.replace_movies(files, ask_id=ask_id)
        elif ask_id is not None:
            self.pending.pop(0)
        return self.snapshot()

    def replace_movies(self, files, *, ask_id=None):
        self.open_pipeline(None, StreamMovie.from_files(files), ask_id=ask_id)

    def stop_viewer(self):
        urls = self.urls + (self.candidate.urls if self.candidate else ())
        if urls and (player := self.kodi.player_for(urls)) is not None:
            self.kodi.stop(player)
        self.urls = ()

    def release_sleep_assertion(self):
        if self.sleep_assertion is not None:
            session.stop_process(self.sleep_assertion)
            self.sleep_assertion = None

    def request_control(self, value):
        action, parameter = control_request(value)
        if action == "stop":
            if self.candidate is not None and self.candidate.urls:
                self.poll_candidate(stopping=True)
            self.refresh_playback(force=True)
            try:
                self.save_watch_later()
            finally:
                self.stop.set()
            return {"ok": True, "status": "idle"}
        self.require_available()
        if action == "pause":
            if parameter and not self.paused:
                self.refresh_playback(force=True)
                self.stop_viewer()
                self.ready = False
                self.paused = True
                try:
                    self.current.close(self.server)
                finally:
                    self.release_sleep_assertion()
                self.save_watch_later()
            elif not parameter and self.paused:
                if self.current.completed and self.current.movie.queue:
                    self.replace_movies(self.current.movie.queue)
                else:
                    self.open_pipeline(self.position)
        elif action == "seek":
            duration = self.current.movie.metadata.get("duration")
            position = min(parameter, max(0, duration - 1 / float(self.current.pipeline.rate))) if duration else parameter
            if self.paused:
                self.position = position
                self.current.completed = False
                self.current.movie.viewer_position = position
            else:
                self.open_pipeline(position)
        elif action in ("audio", "subtitle", "add-subtitle"):
            self.refresh_playback(force=True)
            movie = self.current.movie.with_track(action, parameter)
            if self.paused:
                movie.update_paused_tracks(action, parameter)
                self.current.movie = movie
            else:
                self.open_pipeline(self.position, movie)
        return self.snapshot()

    def close(self):
        self.stop.set()
        with contextlib.ExitStack() as cleanup:
            cleanup.callback(self.server.close)
            cleanup.callback(self.release_sleep_assertion)
            for output in (self.current, self.candidate):
                if output is not None:
                    cleanup.callback(output.close, self.server)
            with contextlib.suppress(RuntimeError):
                self.stop_viewer()


def serve(directory):
    startup = session.read_json(directory / "startup.json")
    (directory / "startup.json").unlink()
    state = Path(startup["state"])
    stream = None
    failure = None
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as server:
            stream = StreamSession(directory, startup)
            signal.signal(signal.SIGTERM, lambda *_: stream.stop.set())
            server.bind(str(directory / "stream.sock"))
            server.listen(4)
            server.settimeout(0.2)
            while not stream.stop.is_set():
                stream.poll()
                if stream.stop.is_set():
                    break
                try:
                    connection, _ = server.accept()
                except socket.timeout:
                    continue
                with connection:
                    connection.settimeout(2)
                    try:
                        with connection.makefile("rb") as handle:
                            data = handle.readline(session.MAX_MESSAGE + 1)
                        request = json.loads(data) if len(data) <= session.MAX_MESSAGE else {}
                        if request.get("token") != startup["token"]:
                            continue
                        command = request.get("command")
                        if command == "ping":
                            result = {"ok": True, "pid": os.getpid()}
                        elif command == "open":
                            result = stream.request_open(request["payload"])
                        elif command == "control":
                            result = stream.request_control(request["payload"])
                        else:
                            result = stream.status()
                    except (OSError, ValueError, RuntimeError, TypeError, KeyError) as error:
                        result = {"ok": False, "status": "error", "message": str(error)}
                        if stream.stop.is_set():
                            failure = str(error)
                    with contextlib.suppress(OSError):
                        connection.sendall((json.dumps(result, allow_nan=False, ensure_ascii=False) + "\n").encode())
    except (OSError, RuntimeError, ValueError) as error:
        failure = str(error)
    finally:
        if stream is not None:
            stream.close()
        if failure is not None:
            with contextlib.suppress(OSError):
                session.atomic_json(state / "stream-error.json", {"ok": False, "status": "error", "message": failure})
        shutil.rmtree(directory, ignore_errors=True)


def stream_failure(state_dir):
    path = state_dir / "stream-error.json"
    try:
        value = session.read_json(path)
        path.unlink()
        return value
    except (OSError, ValueError):
        return None


if __name__ == "__main__":
    serve(Path(sys.argv[1]))
