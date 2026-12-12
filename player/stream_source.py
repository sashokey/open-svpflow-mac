from collections import OrderedDict
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import os
import re
import threading
from uuid import uuid4


class SourceRequest(BaseHTTPRequestHandler):
    def do_GET(self):
        try:
            self.send_source()
        except (BrokenPipeError, ConnectionResetError, TimeoutError):
            pass

    def send_source(self):
        source = self.server
        if self.path not in (source.video_path, source.audio_path):
            self.send_error(404)
            return
        interval = self.headers.get("Range", "bytes=0-")
        match = re.fullmatch(r"bytes=([0-9]{1,19})-([0-9]{0,19})", interval)
        if not match:
            self.send_error(416)
            return
        start = int(match[1])
        stop = min(source.size, int(match[2]) + 1) if match[2] else source.size
        if not start < stop:
            self.send_error(416)
            return
        read = source.read_video if self.path == source.video_path else source.read_audio
        block = read(start)
        if not block:
            self.send_error(410)
            return
        partial = "Range" in self.headers
        self.send_response(206 if partial else 200)
        if partial:
            self.send_header("Content-Range", f"bytes {start}-{stop - 1}/{source.size}")
        self.send_header("Accept-Ranges", "bytes")
        self.send_header("Content-Length", str(stop - start))
        self.end_headers()
        while block:
            chunk = memoryview(block)[start % source.block_size:][:stop - start]
            if not chunk:
                return
            self.wfile.write(chunk)
            start += len(chunk)
            if start == stop:
                return
            block = read(start)

    def log_message(self, format, *args):
        pass


class SharedSource(ThreadingHTTPServer):
    def __init__(self, path, *, block_size=65536, max_bytes=32 * 1024 * 1024):
        self.block_size = block_size
        self.capacity = max_bytes // block_size
        self.blocks = OrderedDict()
        self.condition = threading.Condition()
        self.file = path.open("rb")
        try:
            self.size = os.fstat(self.file.fileno()).st_size
            super().__init__(("127.0.0.1", 0), SourceRequest)
        except OSError:
            self.file.close()
            raise
        self.video_path = "/" + uuid4().hex
        self.audio_path = "/" + uuid4().hex
        base = f"http://127.0.0.1:{self.server_port}"
        self.video_url = base + self.video_path
        self.audio_url = base + self.audio_path
        self.worker = threading.Thread(target=self.serve_forever, args=(0.05,), daemon=True)
        self.worker.start()

    def read_video(self, position):
        offset = position - position % self.block_size
        with self.condition:
            if self.file.closed:
                return None
            if offset not in self.blocks:
                if len(self.blocks) == self.capacity:
                    self.blocks.popitem(last=False)
                self.blocks[offset] = os.pread(self.file.fileno(), self.block_size, offset)
                self.condition.notify_all()
            self.blocks.move_to_end(offset)
            return self.blocks[offset]

    def read_audio(self, position):
        offset = position - position % self.block_size
        with self.condition:
            self.condition.wait_for(lambda: self.file.closed or offset in self.blocks, timeout=2)
            return self.blocks.get(offset)

    def close(self):
        with self.condition:
            self.file.close()
            self.blocks.clear()
            self.condition.notify_all()
        self.shutdown()
        self.server_close()
        self.worker.join()
