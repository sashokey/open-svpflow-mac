from __future__ import annotations

from collections.abc import Iterator, Mapping, Sequence
import contextlib
import fcntl
import json
import math
import os
from pathlib import Path
import plistlib
import queue
import re
import select
import shutil
import signal
import socket
import stat
import struct
import subprocess
import sys
import tempfile
import threading
import time
from typing import TYPE_CHECKING, Protocol
from uuid import uuid4

if TYPE_CHECKING:
    from typing import TypeGuard


MAX_MESSAGE = 262144
SOL_LOCAL = 0
LOCAL_PEERPID = 2


def _is_object(value: object) -> TypeGuard[dict[str, object]]:
    if type(value) is not dict:
        return False
    fields: dict[object, object] = value
    return all(type(key) is str for key in fields)


def require_object(value: object, message: str = "Expected a JSON object") -> dict[str, object]:
    if not _is_object(value):
        raise ValueError(message)
    return value


def require_array(value: object, message: str = "Expected a JSON array") -> list[object]:
    if type(value) is not list:
        raise ValueError(message)
    items: list[object] = value
    return items


def private_directory(path: str | Path) -> Path:
    path = Path(path)
    path.mkdir(mode=0o700, parents=True, exist_ok=True)
    info = path.lstat()
    if not stat.S_ISDIR(info.st_mode) or info.st_uid != os.getuid():
        raise ValueError("Application state must be an owned directory, not a symbolic link")
    path.chmod(0o700)
    return path


def atomic_json(path: str | Path, value: Mapping[str, object]) -> None:
    path = Path(path)
    private_directory(path.parent)
    if path.is_symlink():
        raise ValueError("Application state must not be a symbolic link")
    encoded = json.dumps(value, ensure_ascii=False, allow_nan=False).encode("utf-8")
    if len(encoded) > MAX_MESSAGE:
        raise ValueError("Application state exceeds its size limit")
    descriptor, temporary = tempfile.mkstemp(prefix=".state-", dir=path.parent)
    try:
        with os.fdopen(descriptor, "wb") as stream:
            stream.write(encoded)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary, path)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)


def read_json(path: str | Path) -> dict[str, object]:
    descriptor = os.open(path, os.O_RDONLY | os.O_NONBLOCK | os.O_NOFOLLOW)
    with os.fdopen(descriptor, "rb") as stream:
        info = os.fstat(stream.fileno())
        if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or info.st_size > MAX_MESSAGE:
            raise ValueError("Invalid application state file")
        data = stream.read(MAX_MESSAGE + 1)
    if len(data) > MAX_MESSAGE:
        raise ValueError("Application state exceeds its size limit")
    value: object = json.loads(data)
    return require_object(value, "Application state must be an object")


def media_files(values: object) -> list[str]:
    files = require_array(values, "A list of media files is required")
    if len(files) > 4096:
        raise ValueError("A list of media files is required")
    result = []
    for value in files:
        if type(value) is not str or not value or any(ord(c) < 32 for c in value):
            raise ValueError("Media filenames must not contain control characters")
        if re.match(r"^[A-Za-z][A-Za-z0-9+.-]*:", value):
            result.append(value)
        else:
            path = Path(value).expanduser().resolve()
            if not path.is_file() or not os.access(path, os.R_OK):
                raise ValueError("A readable local movie file is required: " + value)
            result.append(str(path))
    return result


def _remaining(deadline: float) -> float:
    remaining = deadline - time.monotonic()
    if remaining <= 0:
        raise TimeoutError("mpv did not answer in time")
    return remaining


class MpvClient:
    def __init__(self, address: str | Path, timeout: float = 5) -> None:
        self.socket = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.socket.settimeout(timeout)
        try:
            self.socket.connect(str(address))
        except OSError:
            self.socket.close()
            raise
        self.socket.setblocking(False)
        self.pending: dict[int, queue.Queue[dict[str, object]]] = {}
        self.lock = threading.Lock()
        self.writer = threading.Lock()
        self.sequence = 0
        self.identity: str | None = None
        self.closed = False
        self.reader = threading.Thread(target=self._read, daemon=True)
        self.reader.start()

    def _lines(self) -> Iterator[bytes]:
        readable = select.poll()
        readable.register(self.socket, select.POLLIN)
        partial = b""
        while not self.closed:
            readable.poll()
            try:
                data = self.socket.recv(32768)
            except BlockingIOError:
                continue
            if not data:
                if partial:
                    yield partial
                return
            lines = (partial + data).split(b"\n")
            partial = lines.pop()
            for line in lines:
                if len(line) >= MAX_MESSAGE:
                    return
                yield line
            if len(partial) > MAX_MESSAGE:
                return

    def _read(self) -> None:
        try:
            for line in self._lines():
                message: object = json.loads(line)
                value = require_object(message, "Invalid mpv response")
                identifier = value.get("request_id")
                if type(identifier) is not int:
                    continue
                with self.lock:
                    reply = self.pending.pop(identifier, None)
                if reply is not None:
                    reply.put(value)
        except (OSError, ValueError):
            pass
        finally:
            self._disconnect()

    def _disconnect(self) -> None:
        with self.lock:
            if self.closed:
                return
            self.closed = True
            pending = list(self.pending.values())
            self.pending.clear()
        with contextlib.suppress(OSError):
            self.socket.shutdown(socket.SHUT_RDWR)
        for waiting in pending:
            waiting.put({"error": "mpv disconnected"})

    def _send(self, encoded: bytes, deadline: float) -> None:
        if not self.writer.acquire(timeout=_remaining(deadline)):
            raise TimeoutError("mpv did not answer in time")
        offset = 0
        try:
            if self.closed:
                raise RuntimeError("mpv disconnected")
            writable = select.poll()
            writable.register(self.socket, select.POLLOUT)
            data = memoryview(encoded)
            while offset < len(data):
                _remaining(deadline)
                try:
                    count = self.socket.send(data[offset:])
                except BlockingIOError:
                    writable.poll(math.ceil(_remaining(deadline) * 1000))
                    continue
                if not count:
                    raise RuntimeError("mpv disconnected")
                offset += count
        finally:
            if 0 < offset < len(encoded):
                self._disconnect()
            self.writer.release()

    def command(self, command: Sequence[str | int | float | bool], timeout: float = 5) -> object:
        deadline = time.monotonic() + timeout
        reply: queue.Queue[dict[str, object]] = queue.Queue(maxsize=1)
        with self.lock:
            if self.closed:
                raise RuntimeError("mpv disconnected")
            self.sequence += 1
            identifier = self.sequence
            self.pending[identifier] = reply
        try:
            request = {"command": command, "request_id": identifier}
            encoded = (json.dumps(request, ensure_ascii=False) + "\n").encode()
            self._send(encoded, deadline)
            result = reply.get(timeout=_remaining(deadline))
        except queue.Empty as error:
            raise TimeoutError("mpv did not answer in time") from error
        finally:
            with self.lock:
                self.pending.pop(identifier, None)
        if result.get("error") != "success":
            raise RuntimeError("mpv: " + str(result.get("error", "invalid response")))
        return result.get("data")

    def get(self, name: str, default: object = None) -> object:
        try:
            return self.command(["get_property", name])
        except RuntimeError:
            return default

    def close(self) -> None:
        self._disconnect()
        if threading.current_thread() is not self.reader:
            self.reader.join(timeout=1)
        with self.writer:
            self.socket.close()


def rpc(record: Mapping[str, object], command: str, payload: dict[str, object] | None = None,
        timeout: float = 35) -> dict[str, object]:
    address = record.get("socket")
    token = record.get("token")
    if type(address) is not str or type(token) is not str or len(address.encode()) >= 104:
        raise ValueError("Invalid playback session")
    parent = Path(address).parent
    parent_info = parent.lstat()
    socket_info = Path(address).lstat()
    if not stat.S_ISDIR(parent_info.st_mode) or parent_info.st_uid != os.getuid() or parent_info.st_mode & 0o077 or not stat.S_ISSOCK(socket_info.st_mode) or socket_info.st_uid != os.getuid():
        raise ValueError("Playback session is not private")
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as connection:
        connection.settimeout(timeout)
        connection.connect(address)
        request = {"token": token, "command": command, "payload": payload or {}}
        connection.sendall((json.dumps(request, ensure_ascii=False) + "\n").encode())
        with connection.makefile("rb") as stream:
            line = stream.readline(MAX_MESSAGE + 1)
        if not line or len(line) > MAX_MESSAGE:
            raise ValueError("Invalid playback response")
        result: object = json.loads(line)
        if not _is_object(result) or type(result.get("ok")) is not bool:
            raise ValueError("Invalid playback response")
        return result


def _matching_pid(actual: object, expected: object) -> bool:
    return type(actual) is int and actual > 0 and type(expected) is int and actual == expected


def connect_existing(state_dir: str | Path) -> dict[str, object] | None:
    try:
        record = read_json(Path(state_dir) / "session.json")
        result = rpc(record, "ping", timeout=1)
        protocol = result.get("protocol")
        if result.get("ok") is not True or type(protocol) is not int or protocol != 1:
            return None
        if _matching_pid(result.get("pid"), record.get("pid")):
            return record
    except TimeoutError as error:
        raise TimeoutError("The playback session is busy; try again shortly") from error
    except (OSError, ValueError):
        pass
    return None


def gui_bundle(bundle_root: str | Path) -> Path | None:
    root = Path(bundle_root).resolve()
    return root.parent.parent if root.name == "Resources" and root.parent.name == "Contents" and root.parent.parent.suffix == ".app" else None


PLAYER_PROPERTY = "user-data/open-svpflow/"


@contextlib.contextmanager
def locked(state_dir: Path, name: str) -> Iterator[int]:
    descriptor = os.open(state_dir / name, os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW, 0o600)
    with os.fdopen(descriptor, "r+b") as guard:
        info = os.fstat(guard.fileno())
        if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or info.st_nlink != 1:
            raise ValueError("Invalid application state file")
        fcntl.flock(guard, fcntl.LOCK_EX)
        yield guard.fileno()


def saved_session(state_dir: Path) -> dict[str, object]:
    try:
        return read_json(state_dir / "session.json")
    except (OSError, ValueError):
        return {}


def private_player_directory(record: Mapping[str, object]) -> Path | None:
    address = record.get("socket")
    if type(address) is not str or len(address.encode()) >= 104:
        return None
    directory = Path(address).parent
    if directory.parent != Path("/private/tmp") or not directory.name.startswith("osvp-") or Path(address).name != "mpv.sock":
        return None
    try:
        info = directory.lstat()
    except OSError:
        return None
    if stat.S_ISDIR(info.st_mode) and info.st_uid == os.getuid() and not info.st_mode & 0o077:
        return directory
    return None


def connect_player(record: Mapping[str, object]) -> MpvClient | None:
    directory = private_player_directory(record)
    if directory is None or type(record.get("identity")) is not str:
        return None
    socket_path = directory / "mpv.sock"
    client = None
    try:
        info = socket_path.lstat()
        if not stat.S_ISSOCK(info.st_mode) or info.st_uid != os.getuid():
            return None
        client = MpvClient(socket_path, timeout=1)
        identity = client.command(["get_property", PLAYER_PROPERTY + "identity"], timeout=1)
        if type(identity) is str and identity == record["identity"]:
            pid = client.command(["get_property", "pid"], timeout=1)
            if _matching_pid(pid, record.get("pid", pid)):
                client.identity = identity
                return client
    except TimeoutError as error:
        if client is not None:
            client.close()
        raise TimeoutError("The playback session is busy; try again shortly") from error
    except (OSError, RuntimeError):
        pass
    if client is not None:
        client.close()
    return None


def clear_stale_player(state_dir: Path, record: Mapping[str, object]) -> None:
    with contextlib.suppress(FileNotFoundError):
        (state_dir / "session.json").unlink()
    directory = private_player_directory(record)
    if directory is None or type(record.get("identity")) is not str:
        return
    try:
        owner = read_json(directory / "owner.json")
    except (OSError, ValueError):
        return
    if owner.get("identity") != record["identity"]:
        return
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as probe:
            probe.settimeout(0.25)
            probe.connect(str(directory / "mpv.sock"))
    except (FileNotFoundError, ConnectionRefusedError):
        shutil.rmtree(directory, ignore_errors=True)
    except OSError:
        pass


def _playback_status(value: object) -> dict[str, object]:
    if not _is_object(value) or type(value.get("ok")) is not bool or type(value.get("status")) is not str:
        raise RuntimeError("mpv returned an invalid playback status")
    return value


def _deliver(state_dir: Path, result: dict[str, object], output: contextlib.ExitStack | None, *,
             sender: object = None, idle: bool = False) -> dict[str, object]:
    from playback_events import delivery
    with contextlib.ExitStack() as immediate:
        receipt = immediate if output is None else output
        guard = receipt.enter_context(locked(state_dir, "events.lock"))
        current = sender if "failure_id" in result else saved_session(state_dir).get("identity")
        return receipt.enter_context(delivery(state_dir, read_json, result, current=current, idle=idle,
                                              write=atomic_json, guard=guard, limit=MAX_MESSAGE))


def check_startup_reservation(record: Mapping[str, object]) -> None:
    created = record.get("created")
    if "pid" not in record and (type(created) is int or type(created) is float) and 0 <= time.monotonic() - created < 8:
        raise TimeoutError("The playback session is starting; try again shortly")


def status(state_dir: str | Path, *, output: contextlib.ExitStack | None = None) -> dict[str, object]:
    state_dir = private_directory(state_dir)
    with locked(state_dir, "startup.lock"):
        record = saved_session(state_dir)
        client = connect_player(record)
        if client is not None:
            try:
                result = _playback_status(client.get(PLAYER_PROPERTY + "status"))
            finally:
                client.close()
        elif "token" in record and connect_existing(state_dir):
            result = rpc(record, "status", timeout=5)
        else:
            check_startup_reservation(record)
            clear_stale_player(state_dir, record)
            result = {"ok": True, "status": "idle"}
    return _deliver(state_dir, result, output, sender=record.get("identity"), idle=result.get("status") == "idle")


def stop_process(process: subprocess.Popen[bytes]) -> None:
    if process.poll() is None:
        process.terminate()
        try:
            process.wait(timeout=2)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait(timeout=2)


class DetachedPlayer:
    def __init__(self, pid: int) -> None:
        if pid <= 0:
            raise RuntimeError("The launch channel did not identify an mpv process")
        self.pid = pid
        self.exited = False
        self.events = select.kqueue()
        try:
            exit_event = select.kevent(pid, filter=select.KQ_FILTER_PROC,
                                       flags=select.KQ_EV_ADD | select.KQ_EV_ONESHOT,
                                       fflags=select.KQ_NOTE_EXIT)
            self.events.control([exit_event], 0, 0)
        except BaseException:
            self.events.close()
            raise

    def stopped(self, timeout: float = 0) -> bool:
        self.exited = self.exited or bool(self.events.control(None, 1, timeout))
        return self.exited

    def stop(self) -> None:
        for requested_signal in (signal.SIGTERM, signal.SIGKILL):
            if self.stopped():
                return
            with contextlib.suppress(ProcessLookupError):
                os.kill(self.pid, requested_signal)
            if self.stopped(timeout=2):
                return

    def close(self) -> None:
        self.events.close()


def launch_detached_player(directory: Path, command: list[str], environment: dict[str, str],
                           deadline: float) -> DetachedPlayer:
    bundle = directory / "mpv.app"
    contents = bundle / "Contents"
    executable = contents / "MacOS" / "mpv"
    executable.parent.mkdir(parents=True)
    executable.symlink_to(Path(sys.executable).resolve())
    metadata: dict[str, str | bool] = {
        "CFBundleIdentifier": "org.opensvpflow.mac.player",
        "CFBundlePackageType": "APPL",
        "CFBundleExecutable": "mpv",
        "CFBundleName": "mpv",
        "LSUIElement": True,
    }
    with (contents / "Info.plist").open("xb") as manifest:
        plistlib.dump(metadata, manifest)

    address = directory / "launch.sock"
    opener = detached = None
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as listener:
            listener.bind(str(address))
            listener.listen(1)
            listener.settimeout(0.1)
            opener = subprocess.Popen([
                "/usr/bin/open", "-n", "-g", "-a", str(bundle),
                "--args", "-I", "-B", str(Path(__file__).resolve()), str(address),
            ], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            while time.monotonic() < deadline:
                if opener.poll() not in (0, None):
                    raise RuntimeError("LaunchServices could not start mpv.")
                try:
                    connection, _ = listener.accept()
                except TimeoutError:
                    continue
                with connection:
                    connection.settimeout(max(0.1, deadline - time.monotonic()))
                    pid_size = struct.calcsize("i")
                    peer = connection.getsockopt(SOL_LOCAL, LOCAL_PEERPID, pid_size)
                    if len(peer) != pid_size:
                        raise RuntimeError("The launch channel did not identify an mpv process")
                    pid = int.from_bytes(peer, sys.byteorder, signed=True)
                    detached = DetachedPlayer(pid)
                    request = {"command": command, "environment": environment}
                    connection.sendall(json.dumps(request).encode())
                    connection.shutdown(socket.SHUT_WR)
                try:
                    result = opener.wait(timeout=max(0.1, deadline - time.monotonic()))
                except subprocess.TimeoutExpired as error:
                    raise TimeoutError("LaunchServices did not finish starting mpv in time") from error
                if result:
                    raise RuntimeError("LaunchServices could not start mpv.")
                return detached
        raise TimeoutError("LaunchServices did not start mpv in time")
    except BaseException:
        try:
            if detached is not None:
                detached.stop()
        finally:
            if detached is not None:
                detached.close()
            if opener is not None:
                stop_process(opener)
        raise
    finally:
        with contextlib.suppress(FileNotFoundError):
            address.unlink()


def _launch_arguments(value: object) -> tuple[list[str], dict[str, str]]:
    request = require_object(value, "Invalid launch request")
    command: list[str] = []
    for argument in require_array(request.get("command"), "Invalid launch command"):
        if type(argument) is not str:
            raise ValueError("Invalid launch argument")
        command.append(argument)
    if not command or not command[0]:
        raise ValueError("Invalid launch command")
    environment: dict[str, str] = {}
    for key, entry in require_object(request.get("environment"), "Invalid launch environment").items():
        if type(entry) is not str:
            raise ValueError("Invalid launch environment")
        environment[key] = entry
    return command, environment


def exec_detached_player(address: str) -> None:
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as connection:
        connection.settimeout(8)
        connection.connect(address)
        with connection.makefile("rb") as stream:
            request: object = json.load(stream)
    command, environment = _launch_arguments(request)
    sink = os.open(os.devnull, os.O_WRONLY)
    try:
        for descriptor in (1, 2):
            if descriptor == sink:
                os.set_inheritable(sink, True)
            else:
                os.dup2(sink, descriptor)
    finally:
        if sink > 2:
            os.close(sink)
    os.execve(command[0], command, environment)


def start_player(state_dir: Path, bundle_root: Path) -> MpvClient:
    from dependencies import inspect_environment, plugin_directory
    from launch import runtime_environment
    from policy import input_video_graph
    from settings_api import INTERPOLATION_DEFAULTS

    check = inspect_environment(bundle_root)
    if not check.get("ready"):
        raise ValueError(check.get("message", "Playback dependencies are unavailable"))
    runtime = check["runtime"]
    directory = Path(tempfile.mkdtemp(prefix="osvp-", dir="/private/tmp"))
    socket_path = directory / "mpv.sock"
    identity = uuid4().hex
    process: subprocess.Popen[bytes] | DetachedPlayer | None = None
    try:
        atomic_json(directory / "owner.json", {"identity": identity})
        player = bundle_root / "player"
        environment = runtime_environment(runtime.get("vsscript"), config_root=directory / "configuration")
        environment["OPEN_SVPFLOW_GRAPH_DIR"] = str(directory)
        application = gui_bundle(bundle_root)
        config: dict[str, object] = {
            "identity": identity, "runtime": str(directory), "state": str(state_dir),
            "playlist": str(player / "playlist.lua"),
            "module": str(player / "playback.lua"), "quality": str(player / "playback_quality.lua"),
            "plugins": str(plugin_directory(bundle_root)), "graph": str(player / "graph.vpy"),
            "normalizer": input_video_graph(), "application": str(application) if application else None,
            "defaults": INTERPOLATION_DEFAULTS,
        }
        environment["OPEN_SVPFLOW_SESSION"] = json.dumps(config, ensure_ascii=False)
        command = [
            str(runtime["mpv"]), "--idle=yes", "--force-window=no", "--terminal=no", "--input-terminal=no",
            "--input-ipc-server=" + str(socket_path), "--input-builtin-drag-and-drop=no",
            "--script=" + str(player / "compat.lua"),
        ]
        record: dict[str, object] = {"identity": identity, "socket": str(socket_path), "created": time.monotonic()}
        atomic_json(state_dir / "session.json", record)
        deadline = time.monotonic() + 8
        if application is not None and sys.platform == "darwin":
            process = launch_detached_player(directory, command, environment, deadline)
        else:
            process = subprocess.Popen(command, env=environment, stdin=subprocess.DEVNULL,
                                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                       close_fds=True, start_new_session=True)
        record["pid"] = process.pid
        atomic_json(state_dir / "session.json", record)
        while time.monotonic() < deadline:
            client = connect_player(record)
            if client is not None:
                return client
            exited = process.stopped() if isinstance(process, DetachedPlayer) else process.poll() is not None
            if exited:
                raise RuntimeError("mpv exited before its control channel was ready.")
            time.sleep(0.025)
        raise TimeoutError("mpv did not create its local control channel")
    except BaseException:
        try:
            if isinstance(process, DetachedPlayer):
                process.stop()
            elif process is not None:
                stop_process(process)
        finally:
            clear_stale_player(state_dir, {})
            shutil.rmtree(directory, ignore_errors=True)
        raise
    finally:
        if isinstance(process, DetachedPlayer):
            process.close()


class PlaybackChannel(Protocol):
    closed: bool

    @property
    def identity(self) -> str | None: ...

    def command(self, command: list[str], timeout: float) -> object: ...

    def get(self, name: str) -> object: ...


def player_open_request(client: PlaybackChannel, state_dir: Path, files: list[str], action: str,
                        ask_id: str | None = None, *, output: contextlib.ExitStack | None = None) -> dict[str, object]:
    result = _player_reply(client, state_dir, files, action, ask_id)
    if "failure_id" in result:
        return _deliver(state_dir, result, output, sender=client.identity)
    return result


def _player_reply(client: PlaybackChannel, state_dir: Path, files: list[str], action: str,
                  ask_id: str | None) -> dict[str, object]:
    request_id = uuid4().hex
    request = {"id": request_id, "files": files, "action": action}
    if ask_id is not None:
        request["ask_id"] = ask_id
    encoded = json.dumps(request, ensure_ascii=False)
    interrupted = None
    try:
        client.command(["script-message", "open-svpflow-open", encoded], timeout=3)
        deadline = time.monotonic() + 30
        while not client.closed and time.monotonic() < deadline:
            reply = client.get(PLAYER_PROPERTY + "reply")
            if _is_object(reply) and reply.get("id") == request_id:
                return _playback_status(reply.get("result"))
            status = client.get(PLAYER_PROPERTY + "status")
            if _is_object(status) and status.get("status") == "error":
                return _playback_status(status)
            time.sleep(0.025)
    except (OSError, RuntimeError) as error:
        interrupted = error
    from playback_events import for_session
    failure = for_session(state_dir, client.identity, read_json)
    if failure is not None:
        return failure
    if action == "cancel" and client.closed:
        return {"ok": True, "status": "idle"}
    if interrupted is not None:
        raise interrupted
    return {"ok": False, "status": "error", "message": "The movie did not start in time."}


def open_files(state_dir: str | Path, bundle_root: Path, files: object, action: object = "auto",
               ask_id: object = None, *, output: contextlib.ExitStack | None = None) -> dict[str, object]:
    if type(action) is not str or action not in ("auto", "append", "replace", "cancel"):
        raise ValueError("Unsupported new-file action")
    if ask_id is not None and (type(ask_id) is not str or not ask_id or action == "auto"):
        raise ValueError("Invalid playback question")
    sources = [] if action == "cancel" or ask_id is not None else media_files(files)
    if not sources and action != "cancel" and ask_id is None:
        raise ValueError("Choose at least one movie")
    state_dir = private_directory(state_dir)
    with locked(state_dir, "requests.lock"):
        with locked(state_dir, "startup.lock"):
            record = saved_session(state_dir)
            client = connect_player(record)
            if client is None and ask_id is not None:
                return {"ok": True, "status": "idle"}
            if client is None and "token" in record and connect_existing(state_dir):
                return rpc(record, "open", {"files": sources, "action": action})
            started = client is None
            if client is None:
                if action == "cancel":
                    return {"ok": True, "status": "idle"}
                check_startup_reservation(record)
                clear_stale_player(state_dir, record)
                client = start_player(state_dir, bundle_root)
        completed = False
        try:
            result = player_open_request(client, state_dir, sources, action, ask_id, output=output)
            completed = result.get("ok") is True
            if completed and output is not None and action != "cancel" and result.get("status") in ("started", "queued"):
                return _deliver(state_dir, result, output)
            return result
        finally:
            if started and not completed:
                with contextlib.suppress(OSError, RuntimeError, TimeoutError):
                    client.command(["quit"], timeout=1)
            client.close()


if __name__ == "__main__":
    exec_detached_player(sys.argv[1])
