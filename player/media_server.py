from collections import deque
from dataclasses import dataclass, field
from http.server import BaseHTTPRequestHandler, HTTPServer, ThreadingHTTPServer
import math
import re
import threading
import time
from urllib.parse import urlsplit


MEDIA_PATH = re.compile(r"/(g[0-9]+)/(index[0-9]+\.ts|index\.m3u8|open\.strm)")
SEGMENT_NAME = re.compile(r"index([0-9]{1,10})\.ts")
PLAYLIST_NAME = "index.m3u8"
PLAYLIST_SEGMENTS = 12
BUFFER_SECONDS_AHEAD = 6
MAX_BUFFER_BYTES = 256 * 1024 * 1024
MAX_PRODUCERS = 2
MAX_GENERATION_BYTES = 192 * 1024 * 1024
MAX_SEGMENT_BYTES = 16 * 1024 * 1024
MAX_PLAYLIST_BYTES = 64 * 1024
DELIVERY_CHUNK_BYTES = 64 * 1024
DELIVERY_WINDOW = 5
CONTENT_TYPES = {"ts": "video/mp2t", "m3u8": "application/vnd.apple.mpegurl", "strm": "text/plain"}


@dataclass(frozen=True)
class Playlist:
    body: bytes
    durations: dict
    complete: bool

    @property
    def first_segment(self):
        return int(SEGMENT_NAME.fullmatch(next(iter(self.durations)))[1])

    @property
    def last_segment(self):
        return self.first_segment + len(self.durations) - 1

    @classmethod
    def parse(cls, body):
        lines = body.decode("utf-8").splitlines()
        if not lines or lines[0] != "#EXTM3U":
            raise ValueError("Invalid HLS playlist")
        durations = {}
        duration = None
        previous = None
        for line in lines[1:]:
            if line.startswith("#EXTINF:"):
                duration = float(line.removeprefix("#EXTINF:").split(",", 1)[0])
            elif line and not line.startswith("#"):
                match = SEGMENT_NAME.fullmatch(line)
                if not match or duration is None or not math.isfinite(duration) or duration <= 0:
                    raise ValueError("Invalid HLS segment entry")
                number = int(match[1])
                if previous is not None and number != previous + 1:
                    raise ValueError("HLS segments are not consecutive")
                durations[line] = duration
                duration = None
                previous = number
        if not durations or len(durations) > PLAYLIST_SEGMENTS or duration is not None:
            raise ValueError("Invalid HLS segment list")
        return cls(body, durations, "#EXT-X-ENDLIST" in lines)


@dataclass
class MediaGeneration:
    segments: dict = field(default_factory=dict)
    expires: dict = field(default_factory=dict)
    playlist: Playlist = None
    accepting_uploads: bool = True
    position: float = 0
    duration: float = 0
    last_segment: int = -1
    longest_playlist: float = 0
    segment_bytes: int = 0

    def update_playlist(self, playlist, now):
        if not playlist.durations.keys() <= self.segments.keys():
            raise ValueError("HLS playlist references an incomplete segment")
        if self.playlist is not None:
            if (playlist.first_segment < self.playlist.first_segment or playlist.last_segment < self.last_segment or
                    (self.playlist.complete and not playlist.complete)):
                raise ValueError("HLS playlist is older than the published playlist")
            for name in self.playlist.durations.keys() - playlist.durations.keys():
                self.expires[name] = now + self.longest_playlist + self.playlist.durations[name]
        for number, (name, duration) in enumerate(playlist.durations.items(), playlist.first_segment):
            self.expires.pop(name, None)
            if number > self.last_segment:
                self.duration += duration
                self.last_segment = number
        self.longest_playlist = max(self.longest_playlist, sum(playlist.durations.values()))
        self.playlist = playlist

    def discard_expired(self, now):
        for name, deadline in list(self.expires.items()):
            if now >= deadline:
                self.segment_bytes -= len(self.segments.pop(name))
                del self.expires[name]


class MediaRequest(BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_media(include_body=True)

    def do_HEAD(self):
        self.send_media(include_body=False)

    def send_media(self, *, include_body):
        match = MEDIA_PATH.fullmatch(urlsplit(self.path).path)
        if not match or (body := self.server.read_media(*match.groups())) is None:
            self.send_error(404)
            return
        generation, name = match.groups()
        self.send_response(200)
        self.send_header("Content-Type", CONTENT_TYPES[name.rsplit(".", 1)[1]])
        self.send_header("Content-Length", str(len(body)))
        if name == PLAYLIST_NAME:
            self.send_header("Cache-Control", "no-store")
        self.end_headers()
        if include_body:
            self.send_body(generation, name, body)

    def send_body(self, generation, name, body):
        segment = SEGMENT_NAME.fullmatch(name)
        if segment:
            self.server.received_segment(generation)
        sent = 0
        view = memoryview(body)
        try:
            for offset in range(0, len(view), DELIVERY_CHUNK_BYTES):
                chunk = view[offset:offset + DELIVERY_CHUNK_BYTES]
                self.wfile.write(chunk)
                sent += len(chunk)
        except (BrokenPipeError, ConnectionResetError, TimeoutError):
            pass
        if segment and sent:
            self.server.record_delivery(generation, sent)

    def log_message(self, format, *args):
        pass


class UploadRequest(BaseHTTPRequestHandler):
    def do_PUT(self):
        match = MEDIA_PATH.fullmatch(urlsplit(self.path).path)
        if (not match or match[1] != self.server.generation or
                (match[2] != PLAYLIST_NAME and not SEGMENT_NAME.fullmatch(match[2]))):
            self.send_error(404)
            return
        generation, name = match.groups()
        limit = MAX_PLAYLIST_BYTES if name == PLAYLIST_NAME else MAX_SEGMENT_BYTES
        try:
            self.server.media.store(generation, name, self.read_upload(limit))
        except InterruptedError:
            self.send_error(410)
        except OverflowError:
            self.send_error(413)
        except (ValueError, EOFError):
            self.send_error(409)
        else:
            self.send_response(201)
            self.send_header("Content-Length", "0")
            self.end_headers()

    def read_upload(self, limit):
        if self.headers.get("Transfer-Encoding", "").lower() == "chunked":
            return self.read_chunks(limit)
        length = self.headers.get("Content-Length", "")
        if not length.isascii() or not length.isdecimal() or len(length) > 10:
            raise ValueError("Invalid HLS upload length")
        if int(length) > limit:
            raise OverflowError("HLS upload exceeds its limit")
        return self.read_exactly(int(length))

    def read_chunks(self, limit):
        body = bytearray()
        while True:
            line = self.rfile.readline(128)
            if not re.fullmatch(rb"[0-9a-fA-F]+\r\n", line):
                raise ValueError("Invalid HLS chunk length")
            length = int(line, 16)
            if length > limit - len(body):
                raise OverflowError("HLS upload exceeds its limit")
            body.extend(self.read_exactly(length))
            if self.read_exactly(2) != b"\r\n":
                raise ValueError("Invalid HLS chunk ending")
            if length == 0:
                return bytes(body)

    def read_exactly(self, size):
        body = self.rfile.read(size)
        if len(body) != size:
            raise EOFError("Incomplete HLS upload")
        return body

    def log_message(self, format, *args):
        pass


class UploadServer(HTTPServer):
    def __init__(self, media):
        self.media = media
        self.generation = None
        super().__init__(("127.0.0.1", 0), UploadRequest)

    def get_request(self):
        connection, address = super().get_request()
        connection.settimeout(8)
        return connection, address


class MediaServer(ThreadingHTTPServer):
    def __init__(self, address, kodi_address, *, max_bytes=MAX_BUFFER_BYTES, ahead=BUFFER_SECONDS_AHEAD):
        self.kodi_address = kodi_address
        self.max_bytes = max_bytes
        self.ahead = ahead
        self.generations = {}
        self.requests = set()
        self.deliveries = {}
        self.lock = threading.Condition()
        self.worker_slots = threading.BoundedSemaphore(8)
        super().__init__((address, 0), MediaRequest)
        self.upload_servers = []
        try:
            for _ in range(MAX_PRODUCERS):
                self.upload_servers.append(UploadServer(self))
        except OSError:
            for server in self.upload_servers:
                server.server_close()
            self.server_close()
            raise
        self.base = f"http://{address}:{self.server_port}"
        self.workers = [threading.Thread(target=server.serve_forever, daemon=True)
                        for server in (self, *self.upload_servers)]
        for worker in self.workers:
            worker.start()

    def start(self, generation):
        with self.lock:
            if generation in self.generations:
                raise ValueError("This stream generation already exists.")
            for server in self.upload_servers:
                previous = self.generations.get(server.generation)
                if previous is None or not previous.accepting_uploads:
                    self.generations[generation] = MediaGeneration()
                    server.generation = generation
                    return f"http://127.0.0.1:{server.server_port}/{generation}/{PLAYLIST_NAME}"
        raise RuntimeError("Both streaming producers are busy.")

    def store(self, generation, name, body):
        with self.lock:
            media = self.generations.get(generation)
            if media is None or not media.accepting_uploads:
                raise InterruptedError("HLS uploader has stopped")
            if name == PLAYLIST_NAME:
                media.update_playlist(Playlist.parse(body), time.monotonic())
                return
            if not body or len(body) > min(self.max_bytes, MAX_SEGMENT_BYTES):
                raise OverflowError("HLS segment exceeds the buffer limit")
            if name in media.segments:
                if media.segments[name] != body:
                    raise ValueError("HLS segment was already uploaded")
                return
            self.wait_for_space(media, len(body))
            media.segments[name] = body
            media.segment_bytes += len(body)

    def wait_for_space(self, media, size):
        while media.accepting_uploads:
            now = time.monotonic()
            for buffered in self.generations.values():
                buffered.discard_expired(now)
            total_bytes = sum(buffered.segment_bytes for buffered in self.generations.values())
            if (total_bytes + size <= self.max_bytes and media.segment_bytes + size <= MAX_GENERATION_BYTES and
                    media.duration < media.position + self.ahead):
                return
            self.lock.wait(timeout=0.25)
        raise InterruptedError("HLS uploader has stopped")

    def update_position(self, generation, position):
        with self.lock:
            if generation in self.generations:
                self.generations[generation].position = position
                self.lock.notify_all()

    def finish_uploads(self, generation):
        with self.lock:
            if generation in self.generations:
                self.generations[generation].accepting_uploads = False
                self.lock.notify_all()

    def retain(self, *generations):
        with self.lock:
            for name in self.generations.keys() - set(generations):
                self.generations.pop(name).accepting_uploads = False
                self.requests.discard(name)
                self.deliveries.pop(name, None)
            self.lock.notify_all()

    def playlist_status(self, generation):
        with self.lock:
            media = self.generations[generation]
            return media.duration, media.playlist is not None and media.playlist.complete

    def publish(self, generation):
        stream = f"{self.base}/{generation}"
        return stream + "/open.strm", stream + "/" + PLAYLIST_NAME

    def read_media(self, generation, name):
        with self.lock:
            media = self.generations.get(generation)
            if media is None:
                return None
            if name == "open.strm":
                _, playlist = self.publish(generation)
                return f"#KODIPROP:mimetype=application/vnd.apple.mpegurl\n{playlist}\n".encode()
            if name == PLAYLIST_NAME:
                if media.playlist is None:
                    return None
                body = media.playlist.body
                return body if generation in self.requests else opening_manifest(body)
            media.discard_expired(time.monotonic())
            return media.segments.get(name)

    def verify_request(self, request, client_address):
        return client_address[0] == self.kodi_address

    def process_request(self, request, client_address):
        if not self.worker_slots.acquire(blocking=False):
            self.shutdown_request(request)
            return
        request.settimeout(8)
        try:
            super().process_request(request, client_address)
        except (OSError, RuntimeError):
            self.worker_slots.release()
            raise

    def process_request_thread(self, request, client_address):
        try:
            super().process_request_thread(request, client_address)
        finally:
            self.worker_slots.release()

    def received_segment(self, generation):
        with self.lock:
            if generation in self.generations:
                self.requests.add(generation)

    def has_reader(self, generation):
        with self.lock:
            return generation in self.requests

    def record_delivery(self, generation, size, now=None):
        with self.lock:
            if generation in self.generations:
                now = time.monotonic() if now is None else now
                history = self.deliveries.setdefault(generation, deque())
                self.discard_expired_deliveries(history, now)
                history.append((now, size))

    def delivery_mbps(self, generation, now=None):
        with self.lock:
            history = self.deliveries.get(generation)
            if history is not None:
                self.discard_expired_deliveries(history, time.monotonic() if now is None else now)
                if history:
                    return sum(size for _, size in history) * 8 / (DELIVERY_WINDOW * 1_000_000)
        return None

    @staticmethod
    def discard_expired_deliveries(history, now):
        while history and now - history[0][0] >= DELIVERY_WINDOW:
            history.popleft()

    def close(self):
        self.retain()
        for server in (*self.upload_servers, self):
            server.shutdown()
            server.server_close()
        for worker in self.workers:
            worker.join()


def opening_manifest(data):
    lines = data.splitlines(keepends=True)
    segments = [index for index, line in enumerate(lines) if line.strip().endswith(b".ts")]
    return b"".join(lines[:segments[2] + 1]) if len(segments) > 3 else data
