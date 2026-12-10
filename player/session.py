import contextlib
import fcntl
import json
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
from uuid import uuid4


MAX_MESSAGE = 262144
SOL_LOCAL = 0
LOCAL_PEERPID = 2


def private_directory(path):
    path = Path(path)
    path.mkdir(mode=0o700, parents=True, exist_ok=True)
    info = path.lstat()
    if not stat.S_ISDIR(info.st_mode) or info.st_uid != os.getuid():
        raise ValueError("Application state must be an owned directory, not a symbolic link")
    path.chmod(0o700)
    return path


def atomic_json(path, value):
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


def read_json(path):
    descriptor = os.open(path, os.O_RDONLY | os.O_NONBLOCK | getattr(os, "O_NOFOLLOW", 0))
    with os.fdopen(descriptor, "rb") as stream:
        info = os.fstat(stream.fileno())
        if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or info.st_size > MAX_MESSAGE:
            raise ValueError("Invalid application state file")
        data = stream.read(MAX_MESSAGE + 1)
    if len(data) > MAX_MESSAGE:
        raise ValueError("Application state exceeds its size limit")
    value = json.loads(data)
    if type(value) is not dict:
        raise ValueError("Application state must be an object")
    return value


def media_files(values):
    if type(values) is not list or len(values) > 4096:
        raise ValueError("A list of media files is required")
    result = []
    for value in values:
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


class MpvClient:
    def __init__(self, address, timeout=5):
        self.socket = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.socket.settimeout(timeout)
        try:
            self.socket.connect(str(address))
        except OSError:
            self.socket.close()
            raise
        self.socket.settimeout(None)
        self.pending = {}
        self.lock = threading.Lock()
        self.sequence = 0
        self.closed = False
        self.reader = threading.Thread(target=self._read, daemon=True)
        self.reader.start()

    def _read(self):
        try:
            with self.socket.makefile("rb") as stream:
                while True:
                    line = stream.readline(MAX_MESSAGE + 1)
                    if not line or len(line) > MAX_MESSAGE:
                        break
                    value = json.loads(line)
                    identifier = value.get("request_id")
                    with self.lock:
                        reply = self.pending.pop(identifier, None)
                    if reply is not None:
                        reply.put(value)
        except (OSError, ValueError):
            pass
        finally:
            with self.lock:
                self.closed = True
                pending = list(self.pending.values())
                self.pending.clear()
            for reply in pending:
                reply.put({"error": "mpv disconnected"})

    def command(self, command, timeout=5):
        reply = queue.Queue(maxsize=1)
        with self.lock:
            if self.closed:
                raise RuntimeError("mpv disconnected")
            self.sequence += 1
            identifier = self.sequence
            self.pending[identifier] = reply
            encoded = (json.dumps({"command": command, "request_id": identifier}, ensure_ascii=False) + "\n").encode()
            try:
                self.socket.sendall(encoded)
            except OSError:
                self.pending.pop(identifier, None)
                raise
        try:
            result = reply.get(timeout=timeout)
        except queue.Empty as error:
            with self.lock:
                self.pending.pop(identifier, None)
            raise TimeoutError("mpv did not answer in time") from error
        if result.get("error") != "success":
            raise RuntimeError("mpv: " + str(result.get("error", "invalid response")))
        return result.get("data")

    def get(self, name, default=None):
        try:
            return self.command(["get_property", name])
        except RuntimeError:
            return default

    def close(self):
        with contextlib.suppress(OSError):
            self.socket.shutdown(socket.SHUT_RDWR)
        self.socket.close()
        if threading.current_thread() is not self.reader:
            self.reader.join(timeout=1)


def rpc(record, command, payload=None, timeout=35):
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
        connection.sendall((json.dumps({"token": token, "command": command, "payload": payload or {}}, ensure_ascii=False) + "\n").encode())
        with connection.makefile("rb") as stream:
            line = stream.readline(MAX_MESSAGE + 1)
        if not line or len(line) > MAX_MESSAGE:
            raise ValueError("Invalid playback response")
        result = json.loads(line)
        if type(result) is not dict or type(result.get("ok")) is not bool:
            raise ValueError("Invalid playback response")
        return result


def connect_existing(state_dir):
    try:
        record = read_json(Path(state_dir) / "session.json")
        result = rpc(record, "ping", timeout=1)
        if result.get("ok") and result.get("protocol") == 1 and result.get("pid") == record.get("pid"):
            return record
    except TimeoutError as error:
        raise TimeoutError("The playback session is busy; try again shortly") from error
    except (OSError, ValueError):
        pass
    return None


def gui_bundle(bundle_root):
    root = Path(bundle_root).resolve()
    return root.parent.parent if root.name == "Resources" and root.parent.name == "Contents" and root.parent.parent.suffix == ".app" else None


PLAYER_PROPERTY = "user-data/open-svpflow/"


@contextlib.contextmanager
def locked(state_dir, name):
    descriptor = os.open(state_dir / name, os.O_CREAT | os.O_RDWR | getattr(os, "O_NOFOLLOW", 0), 0o600)
    with os.fdopen(descriptor, "r+") as guard:
        fcntl.flock(guard, fcntl.LOCK_EX)
        yield


def saved_session(state_dir):
    try:
        return read_json(state_dir / "session.json")
    except (OSError, ValueError):
        return {}


def private_player_directory(record):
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


def connect_player(record):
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
        if identity == record["identity"]:
            pid = client.command(["get_property", "pid"], timeout=1)
            if type(pid) is int and pid > 0 and pid == record.get("pid", pid):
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


def clear_stale_player(state_dir, record):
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


def playback_failure(state_dir, *, consume=False):
    path = state_dir / "event.json"
    try:
        event = read_json(path)
        if consume:
            path.unlink()
        return event
    except (OSError, ValueError):
        return None


def check_startup_reservation(record):
    created = record.get("created")
    if "pid" not in record and type(created) in (int, float) and 0 <= time.monotonic() - created < 8:
        raise TimeoutError("The playback session is starting; try again shortly")


def status(state_dir):
    state_dir = private_directory(state_dir)
    with locked(state_dir, "startup.lock"):
        record = saved_session(state_dir)
        client = connect_player(record)
        if client is not None:
            try:
                status = client.get(PLAYER_PROPERTY + "status")
                if type(status) is dict and type(status.get("ok")) is bool and type(status.get("status")) is str:
                    return status
                raise RuntimeError("mpv returned an invalid playback status")
            finally:
                client.close()
        if "token" in record and connect_existing(state_dir):
            return rpc(record, "status", timeout=5)
        check_startup_reservation(record)
        clear_stale_player(state_dir, record)
        return playback_failure(state_dir, consume=True) or {"ok": True, "status": "idle"}


def stop_process(process):
    if process.poll() is None:
        process.terminate()
        try:
            process.wait(timeout=2)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait(timeout=2)


class DetachedPlayer:
    def __init__(self, pid):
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

    def stopped(self, timeout=0):
        self.exited = self.exited or bool(self.events.control(None, 1, timeout))
        return self.exited

    def stop(self):
        for requested_signal in (signal.SIGTERM, signal.SIGKILL):
            if self.stopped():
                return
            with contextlib.suppress(ProcessLookupError):
                os.kill(self.pid, requested_signal)
            if self.stopped(timeout=2):
                return

    def close(self):
        self.events.close()


def launch_detached_player(directory, command, environment, deadline):
    bundle = directory / "mpv.app"
    contents = bundle / "Contents"
    executable = contents / "MacOS" / "mpv"
    executable.parent.mkdir(parents=True)
    executable.symlink_to(Path(sys.executable).resolve())
    with (contents / "Info.plist").open("xb") as manifest:
        plistlib.dump({
            "CFBundleIdentifier": "org.opensvpflow.mac.player",
            "CFBundlePackageType": "APPL",
            "CFBundleExecutable": "mpv",
            "CFBundleName": "mpv",
            "LSUIElement": True,
        }, manifest)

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
                    pid, = struct.unpack("i", connection.getsockopt(SOL_LOCAL, LOCAL_PEERPID, pid_size))
                    detached = DetachedPlayer(pid)
                    request = json.dumps({"command": command, "environment": environment})
                    connection.sendall(request.encode())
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


def exec_detached_player(address):
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as connection:
        connection.settimeout(8)
        connection.connect(address)
        with connection.makefile("rb") as stream:
            request = json.load(stream)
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
    command = request["command"]
    os.execve(command[0], command, request["environment"])


def start_player(state_dir, bundle_root):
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
    process = None
    detached = None
    try:
        atomic_json(directory / "owner.json", {"identity": identity})
        player = bundle_root / "player"
        environment = runtime_environment(runtime.get("vsscript"), config_root=directory / "configuration")
        environment["OPEN_SVPFLOW_GRAPH_DIR"] = str(directory)
        application = gui_bundle(bundle_root)
        environment["OPEN_SVPFLOW_SESSION"] = json.dumps({
            "identity": identity, "runtime": str(directory), "state": str(state_dir),
            "module": str(player / "playback.lua"), "quality": str(player / "playback_quality.lua"),
            "plugins": str(plugin_directory(bundle_root)), "graph": str(player / "graph.vpy"),
            "normalizer": input_video_graph(), "application": str(application) if application else None,
            "defaults": INTERPOLATION_DEFAULTS,
        }, ensure_ascii=False)
        command = [
            str(runtime["mpv"]), "--idle=yes", "--force-window=no", "--terminal=no", "--input-terminal=no",
            "--input-ipc-server=" + str(socket_path), "--input-builtin-drag-and-drop=no",
            "--script=" + str(player / "compat.lua"),
        ]
        record = {"identity": identity, "socket": str(socket_path), "created": time.monotonic()}
        atomic_json(state_dir / "session.json", record)
        deadline = time.monotonic() + 8
        if application is not None and sys.platform == "darwin":
            detached = launch_detached_player(directory, command, environment, deadline)
        else:
            process = subprocess.Popen(command, env=environment, stdin=subprocess.DEVNULL,
                                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                       close_fds=True, start_new_session=True)
        record["pid"] = (detached if detached is not None else process).pid
        atomic_json(state_dir / "session.json", record)
        while time.monotonic() < deadline:
            client = connect_player(record)
            if client is not None:
                return client
            exited = detached.stopped() if detached is not None else process.poll() is not None
            if exited:
                raise RuntimeError("mpv exited before its control channel was ready.")
            time.sleep(0.025)
        raise TimeoutError("mpv did not create its local control channel")
    except BaseException:
        try:
            if detached is not None:
                detached.stop()
            if process is not None:
                stop_process(process)
        finally:
            clear_stale_player(state_dir, {})
            shutil.rmtree(directory, ignore_errors=True)
        raise
    finally:
        if detached is not None:
            detached.close()


def player_open_request(client, state_dir, files, action, ask_id=None):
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
            if type(reply) is dict and reply.get("id") == request_id:
                return reply["result"]
            status = client.get(PLAYER_PROPERTY + "status")
            if type(status) is dict and status.get("status") == "error":
                return status
            time.sleep(0.025)
    except (OSError, RuntimeError) as error:
        interrupted = error
    failure = playback_failure(state_dir)
    if failure is not None:
        return failure
    if action == "cancel" and client.closed:
        return {"ok": True, "status": "idle"}
    if interrupted is not None:
        raise interrupted
    return {"ok": False, "status": "error", "message": "The movie did not start in time."}


def open_files(state_dir, bundle_root, files, action="auto", ask_id=None):
    if action not in ("auto", "append", "replace", "cancel"):
        raise ValueError("Unsupported new-file action")
    if ask_id is not None and (type(ask_id) is not str or not ask_id or action == "auto"):
        raise ValueError("Invalid playback question")
    files = [] if action == "cancel" or ask_id is not None else media_files(files)
    if not files and action != "cancel" and ask_id is None:
        raise ValueError("Choose at least one movie")
    state_dir = private_directory(state_dir)
    with locked(state_dir, "requests.lock"):
        with locked(state_dir, "startup.lock"):
            record = saved_session(state_dir)
            client = connect_player(record)
            if client is None and ask_id is not None:
                return {"ok": True, "status": "idle"}
            if client is None and "token" in record and connect_existing(state_dir):
                return rpc(record, "open", {"files": files, "action": action})
            started = client is None
            if started:
                if action == "cancel":
                    return {"ok": True, "status": "idle"}
                check_startup_reservation(record)
                clear_stale_player(state_dir, record)
                playback_failure(state_dir, consume=True)
                client = start_player(state_dir, bundle_root)
        completed = False
        try:
            result = player_open_request(client, state_dir, files, action, ask_id)
            completed = result.get("ok") is True
            return result
        finally:
            if started and not completed:
                with contextlib.suppress(OSError, RuntimeError, TimeoutError):
                    client.command(["quit"], timeout=1)
            client.close()


if __name__ == "__main__":
    exec_detached_player(sys.argv[1])
