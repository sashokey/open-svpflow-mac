from http.client import IncompleteRead
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
from urllib.error import HTTPError
from urllib.request import Request, urlopen

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "player"))
from stream_source import SharedSource


class SharedSourceTests(unittest.TestCase):
    def setUp(self):
        directory = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.movie = directory / "movie.mkv"
        self.movie.write_bytes(b"abcdefghijk")
        self.source = SharedSource(self.movie, block_size=4, max_bytes=8)
        self.addCleanup(self.source.close)

    def read(self, url, interval):
        with urlopen(Request(url, headers={"Range": "bytes=" + interval}), timeout=4) as response:
            return response.headers["Content-Range"], response.read()

    def test_seek_and_replay_use_the_same_bytes_without_a_second_read(self):
        with patch("stream_source.os.pread", wraps=os.pread) as read:
            self.assertEqual(self.read(self.source.video_url, "5-"), ("bytes 5-10/11", b"fghijk"))
            self.assertEqual(self.read(self.source.audio_url, "4-8"), ("bytes 4-8/11", b"efghi"))
            self.assertEqual(self.read(self.source.video_url, "6-7"), ("bytes 6-7/11", b"gh"))
            self.assertEqual(read.call_count, 2)

    def test_evicted_audio_is_never_fetched_from_disk(self):
        self.read(self.source.video_url, "0-")
        with patch("stream_source.os.pread", side_effect=AssertionError("second disk read")):
            with self.assertRaises(HTTPError) as failure:
                self.read(self.source.audio_url, "0-3")
            with failure.exception as response:
                self.assertEqual(response.code, 410)
            self.assertEqual(self.read(self.source.audio_url, "8-"), ("bytes 8-10/11", b"ijk"))

    def test_only_the_two_private_routes_accept_valid_ranges(self):
        for url, interval, status in ((self.source.video_url + "/other", "0-", 404),
                                      (self.source.video_url, "11-", 416),
                                      (self.source.audio_url, "4-2", 416)):
            with self.subTest(interval=interval), self.assertRaises(HTTPError) as failure:
                self.read(url, interval)
            with failure.exception as response:
                self.assertEqual(response.code, status)

    def test_audio_connection_cannot_complete_by_reading_an_uncached_tail(self):
        self.read(self.source.video_url, "0-3")
        with patch("stream_source.os.pread", side_effect=AssertionError("second disk read")):
            with self.assertRaises(IncompleteRead) as failure:
                self.read(self.source.audio_url, "0-")
        self.assertEqual(failure.exception.partial, b"abcd")
