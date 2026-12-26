from concurrent.futures import Future, ThreadPoolExecutor
import json
from pathlib import Path
import socket
import sys
import tempfile
import time
from typing import override
import unittest
from unittest.mock import patch


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "player"))
import session


class Clock:
    elapsed = 0.0

    def monotonic(self) -> float:
        return time.monotonic() + self.elapsed


class ClientTests(unittest.TestCase):
    large = "é" * 110_000

    @override
    def setUp(self) -> None:
        self.workers = ThreadPoolExecutor(max_workers=3)
        self.addCleanup(self.workers.shutdown)
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        address = str(Path(directory.name) / "player.sock")
        with socket.socket(socket.AF_UNIX) as server:
            server.bind(address)
            server.listen()
            self.client = session.MpvClient(address)
            self.addCleanup(self.client.close)
            self.peer, _ = server.accept()
        self.addCleanup(self.peer.close)
        self.peer.settimeout(3)
        self.client.socket.setsockopt(socket.SOL_SOCKET, socket.SO_SNDBUF, 8192)

    def send(self, value: str, timeout: float = 10) -> Future[object]:
        return self.workers.submit(self.client.command, ["script-message", value], timeout)

    def request(self, value: str) -> int:
        with self.peer.makefile("rb") as stream:
            raw: object = json.loads(stream.readline())
        message = session.require_object(raw)
        expected = ["script-message", value]
        self.assertEqual(message["command"], expected)
        identifier = message["request_id"]
        if type(identifier) is not int:
            self.fail("Expected a numeric request ID")
        return identifier

    def reply(self, identifier: int, data: str) -> bytes:
        message = {"request_id": identifier, "error": "success", "data": data}
        return (json.dumps(message) + "\n").encode()

    def test_full_socket_times_out_and_never_appends_to_partial_request(self) -> None:
        blocked = self.send(self.large, 0.25)
        self.assertEqual(self.peer.recv(1, socket.MSG_PEEK), b"{")
        self.assertIsInstance(blocked.exception(timeout=2), TimeoutError)
        self.assertTrue(self.client.closed)
        with self.assertRaisesRegex(RuntimeError, "disconnected"):
            self.client.command(["quit"])
        with self.peer.makefile("rb") as stream:
            partial = stream.read()
        self.assertTrue(partial.startswith(b"{"))
        self.assertNotIn(b"\n", partial)

    def test_waiting_writer_times_out_without_corrupting_active_request(self) -> None:
        active = self.send(self.large)
        self.assertEqual(self.peer.recv(1, socket.MSG_PEEK), b"{")
        waiting = self.send("expired", 0.15)
        self.assertIsInstance(waiting.exception(timeout=2), TimeoutError)
        self.peer.sendall(self.reply(self.request(self.large), "first"))
        self.assertEqual(active.result(timeout=2), "first")
        next_request = self.send("next")
        self.peer.sendall(self.reply(self.request("next"), "second"))
        self.assertEqual(next_request.result(timeout=2), "second")

    def test_reader_delivers_reply_while_another_writer_is_blocked(self) -> None:
        first = self.send("first")
        identifier = self.request("first")
        blocked = self.send(self.large)
        self.assertEqual(self.peer.recv(1, socket.MSG_PEEK), b"{")
        self.peer.sendall(self.reply(identifier, "received"))
        self.assertEqual(first.result(timeout=2), "received")
        self.client.close()
        self.assertIsInstance(blocked.exception(timeout=2), (OSError, RuntimeError))
        self.assertFalse(self.client.reader.is_alive())

    def test_partial_writes_share_one_deadline(self) -> None:
        clock = Clock()
        with patch.object(session, "time", clock):
            blocked = self.send(self.large)
            self.assertEqual(self.peer.recv(1, socket.MSG_PEEK), b"{")
            clock.elapsed = 11
            with self.peer.makefile("rb") as stream:
                self.assertFalse(stream.readline().endswith(b"\n"))
            self.assertIsInstance(blocked.exception(timeout=2), TimeoutError)

    def test_reply_uses_the_remaining_write_budget(self) -> None:
        clock = Clock()
        with patch.object(session, "time", clock):
            pending = self.send(self.large)
            self.assertEqual(self.peer.recv(1, socket.MSG_PEEK), b"{")
            clock.elapsed = 9
            self.request(self.large)
            self.assertIsInstance(pending.exception(timeout=3), TimeoutError)
        self.assertFalse(self.client.closed)

    def test_concurrent_commands_accept_replies_in_reverse_order(self) -> None:
        first = self.send("first")
        first_id = self.request("first")
        second = self.send("second")
        second_id = self.request("second")
        self.peer.sendall(self.reply(second_id, "two") + self.reply(first_id, "one"))
        self.assertEqual(second.result(timeout=2), "two")
        self.assertEqual(first.result(timeout=2), "one")

    def test_late_reply_is_ignored_and_fragmented_reply_reaches_next_request(self) -> None:
        expired = self.send("old", 0.2)
        old_id = self.request("old")
        self.assertIsInstance(expired.exception(timeout=2), TimeoutError)
        current = self.send("new")
        new_id = self.request("new")
        self.assertNotEqual(old_id, new_id)
        answer = self.reply(new_id, "new" * 20_000)
        self.peer.sendall(self.reply(old_id, "stale") + answer[:11])
        self.peer.sendall(answer[11:])
        self.assertEqual(current.result(timeout=2), "new" * 20_000)

    def test_oversized_response_disconnects_the_reader(self) -> None:
        pending = self.send("read")
        identifier = self.request("read")
        self.peer.sendall(self.reply(identifier, "x" * session.MAX_MESSAGE)[:session.MAX_MESSAGE + 1])
        self.assertIsInstance(pending.exception(timeout=2), RuntimeError)
        self.assertTrue(self.client.closed)
