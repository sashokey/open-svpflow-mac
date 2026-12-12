import codecs
from ipaddress import IPv4Address, IPv4Network
import json
import re
import socket
import time


PORT = 9090
MAX_REPLY = 1024 * 1024
DISPLAY_LOOKUP_TIMEOUT = 1
PRIVATE_NETWORKS = tuple(IPv4Network(network) for network in ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"))
DISPLAY_LABELS = ("System.ScreenMode", "System.ScreenResolution")
DISPLAY_MODE = re.compile(
    r"\s*([0-9]{1,5})\s*[x×]\s*([0-9]{1,5})p?\s*@\s*([0-9]{1,5}(?:[.,][0-9]{1,9})?)\s*(?:Hz)?\s*(?:-.*)?",
    re.IGNORECASE,
)


class KodiClient:
    def __init__(self, host):
        try:
            address = IPv4Address(socket.gethostbyname(host))
        except OSError as error:
            raise RuntimeError(f"Could not resolve the Kodi address {host}.") from error
        if not (address.is_loopback or address.is_link_local or any(address in network for network in PRIVATE_NETWORKS)):
            raise RuntimeError("The Kodi address must resolve to a local IPv4 address.")
        self.host = str(address)
        self.local_address = None
        self.response_ms = None
        if self.call("JSONRPC.Ping") != "pong":
            raise RuntimeError(f"Kodi at {host} did not respond to JSON-RPC.")

    def call(self, method, params=None, *, deadline=None):
        request = json.dumps({"jsonrpc": "2.0", "id": 1, "method": method, "params": params or {}})
        decoder = json.JSONDecoder()
        started = time.monotonic()
        self.response_ms = None
        try:
            with socket.create_connection((self.host, PORT), timeout=self.timeout(deadline)) as connection:
                self.local_address = connection.getsockname()[0]
                connection.sendall((request + "\n").encode())
                pending = ""
                total = 0
                utf8 = codecs.getincrementaldecoder("utf-8")()
                while total < MAX_REPLY:
                    connection.settimeout(self.timeout(deadline))
                    chunk = connection.recv(4096)
                    if not chunk:
                        break
                    total += len(chunk)
                    pending += utf8.decode(chunk)
                    while pending.strip():
                        pending = pending.lstrip()
                        try:
                            reply, end = decoder.raw_decode(pending)
                        except ValueError:
                            break
                        pending = pending[end:]
                        if not isinstance(reply, dict) or reply.get("id") != 1:
                            continue
                        self.response_ms = (time.monotonic() - started) * 1000
                        if "result" not in reply:
                            error = reply.get("error")
                            message = error.get("message") if isinstance(error, dict) else None
                            if not isinstance(message, str):
                                message = "The command failed."
                            raise RuntimeError(f"Kodi rejected {method}: {message}")
                        return reply["result"]
        except OSError as error:
            raise RuntimeError(f"Could not reach Kodi at {self.host}:{PORT}. Check its address and remote control setting.") from error
        raise RuntimeError(f"Kodi returned no response to {method}.")

    @staticmethod
    def timeout(deadline):
        remaining = 1 if deadline is None else deadline - time.monotonic()
        if remaining <= 0:
            raise TimeoutError("Kodi did not respond in time.")
        return min(1, remaining)

    def open(self, url):
        self.call("Player.Open", {"item": {"file": url}, "options": {"resume": False}})

    def display_mode(self):
        deadline = time.monotonic() + DISPLAY_LOOKUP_TIMEOUT
        labels = self.call("XBMC.GetInfoLabels", {"labels": list(DISPLAY_LABELS)}, deadline=deadline)
        if isinstance(labels, dict):
            for name in DISPLAY_LABELS:
                label = labels.get(name)
                match = DISPLAY_MODE.fullmatch(label) if isinstance(label, str) else None
                if match is not None:
                    width, height, refresh = match.groups()
                    return {"width": int(width), "height": int(height), "fps": refresh.replace(",", ".")}
        raise ValueError("Kodi did not report its display mode.")

    def player_for(self, urls, *, deadline=None):
        for item in self.call("Player.GetActivePlayers", deadline=deadline):
            if item.get("type") == "video":
                player = item["playerid"]
                if self.player_matches(player, urls, deadline=deadline):
                    return player
        return None

    def player_matches(self, player, urls, *, deadline=None):
        result = self.call("Player.GetItem", {"playerid": player, "properties": ["file"]}, deadline=deadline)
        return result.get("item", {}).get("file") in urls

    def playback(self, player, *, deadline=None, require_audio=False):
        properties = ["time", "currentaudiostream"] if require_audio else ["time"]
        result = self.call("Player.GetProperties", {"playerid": player, "properties": properties}, deadline=deadline)
        if require_audio:
            audio = result.get("currentaudiostream")
            index = audio.get("index") if isinstance(audio, dict) else None
            if type(index) is not int or index < 0:
                return None
        value = result["time"]
        return value["hours"] * 3600 + value["minutes"] * 60 + value["seconds"] + value["milliseconds"] / 1000

    def stop(self, player):
        self.call("Player.Stop", {"playerid": player})
