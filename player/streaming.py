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
                            track_metadata, watch_later_preferences, write_watch_later)


FINAL_PLAYLIST_TIMEOUT = 12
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


class StreamSession:
    def __init__(self, directory, startup):
        self.directory = directory
        self.state = Path(startup["state"])
        self.resources = Path(startup["resources"])
        self.runtime = startup["runtime"]
        self.watch_later = startup.get("watch_later", {})
        self.files = list(startup["files"])
        self.movie = self.files.pop(0)
        self.environment = runtime_environment(self.runtime["vsscript"], config_root=directory / "configuration")
        self.environment["OPEN_SVPFLOW_GRAPH_DIR"] = str(directory)
        self.stop = threading.Event()
        self.pending = []
        self.failure = None
        self.sequence = 0
        self.pipeline = None
        self.viewer_generation = None
        self.sleep_assertion = None
        self.urls = ()
        self.viewer_position = None
        self.position = 0.0
        self.paused = False
        self.metadata = {}
        self.audio = "auto"
        self.subtitle = "auto"
        self.external_subtitles = []
        profile = startup["profile"]
        self.kodi = KodiClient(profile["kodi_host"])
        self.profile, self.display_match = resolve_stream_display(self.kodi, profile)
        self.server = MediaServer(self.kodi.local_address, self.kodi.host)
        try:
            self.open_pipeline(None)
        except (OSError, ValueError, RuntimeError):
            self.close()
            raise

    def save_watch_later(self, complete=False):
        if complete or self.viewer_position:
            write_watch_later(self.watch_later, self.movie, self.viewer_position,
                              self.audio, self.subtitle, complete=complete)

    def open_pipeline(self, start):
        previous = self.pipeline
        previous_generation = self.generation if previous else None
        self.sequence += 1
        generation = f"g{self.sequence}"
        address = self.directory / f"p{self.sequence}.sock"
        settings = load_document(self.state / "settings.json")
        upload_url = self.server.start(generation)
        try:
            preferences = self.watch_later if start is None else dict(self.watch_later, resume=False)
            preferences = prepare_watch_later(preferences, self.movie, self.directory / f"resume-{self.sequence}")
            argv = producer_command(self.runtime["mpv"], self.resources, plugin_directory(self.resources), settings,
                                    self.profile, address, self.movie, start, self.audio, self.subtitle,
                                    self.external_subtitles, attempt=self.sequence, watch_later=preferences,
                                    upload_url=upload_url)
            report = self.directory / f"graph-{self.sequence}.json"
            pipeline = StreamPipeline(argv, address, self.environment, self.profile, report)
        except (OSError, ValueError, RuntimeError):
            self.server.retain(previous_generation, self.viewer_generation)
            raise
        self.pipeline = pipeline
        self.generation = generation
        self.offset = start or 0
        self.position = self.offset
        self.paused = False
        self.ready = False
        self.viewer_seen = False
        self.missing_since = None
        self.next_refresh = 0
        self.deadline = time.monotonic() + 24
        self.final_playlist_deadline = None
        if previous is not None:
            self.server.finish_uploads(previous_generation)
            previous.close()
        self.server.retain(generation, self.viewer_generation)

    def open_on_kodi(self):
        pipeline = self.pipeline
        require_graph_output(pipeline.report, pipeline.rate)
        client = pipeline.connect_player()
        if client is not None:
            self.metadata = track_metadata(client, Path(self.movie).name)
            self.offset = self.metadata["start"] or self.offset
            for kind, field in (("audio", "audio"), ("sub", "subtitle")):
                selected = next((track["id"] for track in self.metadata["tracks"]
                                 if track["type"] == kind and track["selected"]), None)
                if selected is not None:
                    setattr(self, field, selected)
        entry, playlist = self.server.publish(self.generation)
        self.kodi.open(entry)
        self.urls = (entry, playlist)
        if self.sleep_assertion is None or self.sleep_assertion.poll() is not None:
            self.sleep_assertion = subprocess.Popen(
                ["/usr/bin/caffeinate", "-i", "-w", str(os.getpid())],
                stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            )
        self.position = self.offset
        self.ready = True
        self.deadline = time.monotonic() + 18

    def poll(self):
        pipeline = self.pipeline
        if pipeline is None or self.paused or self.stop.is_set():
            return
        exited = pipeline.exited
        finished = exited and pipeline.finished
        duration, complete = self.server.playlist_status(self.generation)
        if exited and (not finished or not complete):
            now = time.monotonic()
            if finished and self.final_playlist_deadline is None:
                self.final_playlist_deadline = now + FINAL_PLAYLIST_TIMEOUT
            if not finished or now >= self.final_playlist_deadline:
                require_graph_output(pipeline.report, pipeline.rate)
                raise RuntimeError("mpv stopped before it could finish the HLS stream.")
        if not self.ready:
            if duration >= 3 or (duration > 0 and finished and complete):
                self.open_on_kodi()
            elif time.monotonic() > self.deadline or (finished and complete):
                require_graph_output(pipeline.report, pipeline.rate)
                raise RuntimeError("mpv did not prepare a playable HLS segment.")
            return
        if self.viewer_generation != self.generation and self.server.has_reader(self.generation):
            self.viewer_generation = self.generation
            self.server.retain(self.generation)
        self.refresh_playback()
        if not self.viewer_seen and time.monotonic() > self.deadline:
            raise RuntimeError("Kodi did not start playing the HLS stream. Check the Mac’s local network access.")

    def refresh_playback(self, force=False):
        if not self.ready or not self.urls or not force and time.monotonic() < self.next_refresh:
            return
        self.next_refresh = time.monotonic() + 0.4
        deadline = time.monotonic() + 0.4
        try:
            player = self.kodi.player_for(self.urls, deadline=deadline)
            if player is not None:
                offset = self.kodi.playback(player, deadline=deadline)
                self.viewer_seen = True
                self.missing_since = None
                duration = self.source_duration()
                timestamp = self.offset + offset
                self.position = min(duration, timestamp) if duration else timestamp
                self.viewer_position = self.position
                self.server.update_position(self.generation, offset)
                return
        except RuntimeError:
            return
        if self.viewer_seen:
            now = time.monotonic()
            if self.missing_since is None:
                self.missing_since = now
            elif now - self.missing_since >= 1.5:
                finished = self.pipeline.finished
                if finished and not self.server.playlist_status(self.generation)[1]:
                    return
                complete = finished and self.reached_source_end()
                if complete and self.files:
                    self.replace_movies(self.files)
                else:
                    self.save_watch_later(complete)
                    self.stop.set()

    def source_duration(self):
        duration = self.metadata.get("duration") or 0
        if not duration and self.pipeline.finished:
            duration = self.offset + self.server.playlist_status(self.generation)[0]
        return duration

    def reached_source_end(self):
        duration = self.source_duration()
        return self.viewer_seen and duration > 0 and self.position >= duration - 3

    def snapshot(self):
        duration = self.source_duration()
        response = self.kodi.response_ms
        playback = {"title": self.metadata.get("title") or Path(self.movie).name,
                    "position": min(self.position, duration) if duration else self.position,
                    "paused": self.paused, "duration": duration, "tracks": self.metadata.get("tracks", []),
                    "target_fps": float(self.pipeline.rate),
                    "connection": {"reachable": response is not None, "response_ms": response,
                                   "sent_mbps": self.server.delivery_mbps(self.generation)}}
        if self.display_match is not None:
            playback["display_match"] = self.display_match
        status = "started" if self.viewer_seen else "starting"
        result = {"ok": True, "status": status, "after_start": "keep_open", "output": "hls", "playback": playback}
        if self.pending:
            result.update(status="ask", files=self.pending[0][1], ask_id=self.pending[0][0])
        return result

    def request_open(self, request):
        action, files, ask_id = request["action"], request["files"], request["ask_id"]
        if ask_id is not None:
            if not self.pending or self.pending[0][0] != ask_id:
                return dict(self.snapshot(), stale_ask=True)
            _, files = self.pending.pop(0)
        if action == "auto":
            action = request["preference"]
        if action == "ask":
            self.pending.append((uuid4().hex, files))
        if action == "append":
            self.files.extend(files)
        if action == "replace" and files:
            self.replace_movies(files)
        return self.snapshot()

    def replace_movies(self, files):
        complete = (self.pipeline.finished and self.server.playlist_status(self.generation)[1] and
                    self.reached_source_end())
        self.save_watch_later(complete=complete)
        self.movie, self.files = files[0], files[1:]
        self.viewer_position, self.audio, self.subtitle = None, "auto", "auto"
        self.external_subtitles, self.metadata = [], {}
        self.open_pipeline(None)

    def stop_viewer(self):
        if self.urls and (player := self.kodi.player_for(self.urls)) is not None:
            self.kodi.stop(player)
        self.urls = ()

    def release_sleep_assertion(self):
        if self.sleep_assertion is not None:
            session.stop_process(self.sleep_assertion)
            self.sleep_assertion = None

    def request_control(self, value):
        action, parameter = control_request(value)
        if action == "stop":
            self.refresh_playback(force=True)
            try:
                self.save_watch_later()
            finally:
                self.stop.set()
            return {"ok": True, "status": "idle"}
        if action == "pause":
            if parameter and not self.paused:
                self.refresh_playback(force=True)
                self.stop_viewer()
                self.ready = False
                self.paused = True
                try:
                    self.server.finish_uploads(self.generation)
                    self.pipeline.close()
                finally:
                    self.release_sleep_assertion()
                self.save_watch_later()
            elif not parameter and self.paused:
                self.open_pipeline(self.position)
        elif action == "seek":
            duration = self.metadata.get("duration")
            position = min(parameter, max(0, duration - 1 / float(self.pipeline.rate))) if duration else parameter
            if self.paused:
                self.position = position
            else:
                self.open_pipeline(position)
        elif action in ("audio", "subtitle"):
            self.refresh_playback(force=True)
            setattr(self, action, parameter)
            if self.paused:
                kind = "audio" if action == "audio" else "sub"
                for track in self.metadata.get("tracks", []):
                    if track["type"] == kind:
                        track["selected"] = track["id"] == parameter
            else:
                self.open_pipeline(self.position)
        elif action == "add-subtitle":
            self.refresh_playback(force=True)
            if parameter not in self.external_subtitles:
                self.external_subtitles.append(parameter)
            self.subtitle = "auto"
            if not self.paused:
                self.open_pipeline(self.position)
        return self.snapshot()

    def close(self):
        self.stop.set()
        try:
            with contextlib.suppress(RuntimeError):
                self.stop_viewer()
            if self.pipeline is not None:
                self.server.finish_uploads(self.generation)
                self.pipeline.close()
        finally:
            try:
                self.release_sleep_assertion()
            finally:
                self.server.close()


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
                            stream.refresh_playback()
                            result = stream.snapshot()
                    except (OSError, ValueError, RuntimeError, TypeError, KeyError) as error:
                        result = {"ok": False, "status": "error", "message": str(error)}
                    with contextlib.suppress(OSError):
                        connection.sendall((json.dumps(result, allow_nan=False, ensure_ascii=False) + "\n").encode())
    except (OSError, RuntimeError, ValueError) as error:
        failure = str(error)
    finally:
        if stream is not None:
            stream.close()
            failure = stream.failure or failure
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
