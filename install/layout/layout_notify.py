#!/usr/bin/env python3
"""Track the active kmscon XKB layout and publish it for the panel.

kmscon keeps its XKB group private. This small root service watches the same
evdev modifier keys that drive grp:*_toggle, advances a layout index, and writes
the active layout name to /run/tty-btw/layout. It never logs key contents.
"""

from __future__ import annotations

import glob
import os
import pwd
import re
import selectors
import struct
import subprocess
import sys
import time

KMS_CONF = os.environ.get("TTY_BTW_KMS_CONF", "/etc/kmscon/kmscon.conf")
OUT_FILE = os.environ.get("TTY_BTW_LAYOUT_FILE", "/run/tty-btw/layout")

EVENT = struct.Struct("llHHi")
EV_KEY = 1

KEY_LEFTSHIFT = 42
KEY_RIGHTSHIFT = 54
KEY_LEFTCTRL = 29
KEY_RIGHTCTRL = 97
KEY_LEFTALT = 56
KEY_RIGHTALT = 100
KEY_LEFTMETA = 125
KEY_RIGHTMETA = 126
KEY_SPACE = 57
KEY_CAPSLOCK = 58

SHIFT = {KEY_LEFTSHIFT, KEY_RIGHTSHIFT}
CTRL = {KEY_LEFTCTRL, KEY_RIGHTCTRL}
ALT = {KEY_LEFTALT, KEY_RIGHTALT}
META = {KEY_LEFTMETA, KEY_RIGHTMETA}

MODIFIERS = {
    "shift": SHIFT,
    "ctrl": CTRL,
    "alt": ALT,
    "meta": META,
}


def log(message: str) -> None:
    print(f"tty-btw-layout: {message}", file=sys.stderr, flush=True)


def read_config() -> tuple[list[str], str]:
    layout_value = ""
    options = ""
    try:
        with open(KMS_CONF, encoding="utf-8") as fh:
            for line in fh:
                line = line.strip()
                if line.startswith("xkb-layout="):
                    layout_value = line.split("=", 1)[1]
                elif line.startswith("xkb-options="):
                    options = line.split("=", 1)[1]
    except OSError:
        pass

    names = [part.strip().split("(")[0].upper() for part in layout_value.split(",") if part.strip()]
    if not names:
        names = ["US"]
    match = re.search(r"grp:([a-z_]+)_toggle", options)
    toggle = match.group(1) if match else "alt_shift"
    return names, toggle


def write_layout(name: str) -> None:
    directory = os.path.dirname(OUT_FILE)
    if directory:
        os.makedirs(directory, exist_ok=True)
    tmp = f"{OUT_FILE}.tmp"
    try:
        with open(tmp, "w", encoding="utf-8") as fh:
            fh.write(name + "\n")
        os.replace(tmp, OUT_FILE)
    except OSError as exc:
        log(f"cannot write {OUT_FILE}: {exc}")


def refresh_tmux_status() -> None:
    """Ask every user tmux client to redraw its status line at once."""
    try:
        entries = list(os.scandir("/run/user"))
    except OSError:
        return
    for entry in entries:
        if not entry.name.isdigit():
            continue
        try:
            user = pwd.getpwuid(int(entry.name)).pw_name
        except KeyError:
            continue
        try:
            clients = subprocess.run(
                ["runuser", "-u", user, "--", "tmux", "list-clients", "-F", "#{client_name}"],
                capture_output=True,
                text=True,
                timeout=2,
                check=False,
            )
        except (OSError, subprocess.TimeoutExpired):
            continue
        if clients.returncode != 0:
            continue
        for client in clients.stdout.splitlines():
            if not client:
                continue
            try:
                subprocess.run(
                    ["runuser", "-u", user, "--", "tmux", "refresh-client", "-S", "-t", client],
                    capture_output=True,
                    timeout=2,
                    check=False,
                )
            except (OSError, subprocess.TimeoutExpired):
                pass


class LayoutWatcher:
    def __init__(self) -> None:
        self.names, self.toggle = read_config()
        self.index = 0
        self.pressed: set[int] = set()
        self.space_down = False
        self.selector = selectors.DefaultSelector()
        self.fds: dict[int, str] = {}
        self.buffers: dict[int, bytes] = {}
        self.last_scan = 0.0

    def write(self, refresh: bool = False) -> None:
        write_layout(self.names[self.index % len(self.names)])
        if refresh:
            refresh_tmux_status()

    def advance(self) -> None:
        if len(self.names) < 2:
            return
        self.index = (self.index + 1) % len(self.names)
        self.write(refresh=True)

    def is_down(self, group: set[int]) -> bool:
        return bool(self.pressed & group)

    def handle_press(self, code: int) -> None:
        if code in self.pressed:
            return
        self.pressed.add(code)

        if self.toggle == "caps_lock" and code == KEY_CAPSLOCK:
            self.advance()
            return
        if self.toggle == "alt_shift":
            if code in ALT and self.is_down(SHIFT):
                self.advance()
            elif code in SHIFT and self.is_down(ALT):
                self.advance()
        elif self.toggle == "ctrl_shift":
            if code in CTRL and self.is_down(SHIFT):
                self.advance()
            elif code in SHIFT and self.is_down(CTRL):
                self.advance()
        elif self.toggle == "win_space":
            if code == KEY_SPACE:
                if self.is_down(META):
                    self.advance()
            elif code in META and self.space_down:
                self.advance()

    def handle_release(self, code: int) -> None:
        self.pressed.discard(code)
        if code == KEY_SPACE:
            self.space_down = False

    def handle_event(self, event_type: int, code: int, value: int) -> None:
        if event_type != EV_KEY:
            return
        if code == KEY_SPACE and value in (1, 2):
            if not self.space_down and self.toggle == "win_space" and self.is_down(META):
                self.advance()
            self.space_down = value != 0
            return
        if value == 1:
            self.handle_press(code)
        elif value == 0:
            self.handle_release(code)

    def scan(self) -> None:
        for path in glob.glob("/dev/input/event*"):
            if path in self.fds.values():
                continue
            try:
                fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK)
            except OSError:
                continue
            self.fds[fd] = path
            self.buffers[fd] = b""
            self.selector.register(fd, selectors.EVENT_READ, fd)

    def close_fd(self, fd: int) -> None:
        try:
            self.selector.unregister(fd)
        except Exception:
            pass
        try:
            os.close(fd)
        except OSError:
            pass
        self.fds.pop(fd, None)
        self.buffers.pop(fd, None)

    def read_fd(self, fd: int) -> None:
        try:
            data = os.read(fd, EVENT.size * 32)
        except OSError:
            self.close_fd(fd)
            return
        if not data:
            self.close_fd(fd)
            return
        buffer = self.buffers.get(fd, b"") + data
        offset = 0
        while len(buffer) - offset >= EVENT.size:
            _sec, _usec, event_type, code, value = EVENT.unpack_from(buffer, offset)
            offset += EVENT.size
            self.handle_event(event_type, code, value)
        self.buffers[fd] = buffer[offset:]

    def run(self) -> None:
        self.write()
        while True:
            now = time.monotonic()
            if now - self.last_scan > 5:
                self.scan()
                self.last_scan = now
            for key, _mask in self.selector.select(timeout=1.0):
                self.read_fd(key.data)


def main() -> int:
    if os.geteuid() != 0:
        log("must run as root to read /dev/input")
        return 1
    LayoutWatcher().run()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
