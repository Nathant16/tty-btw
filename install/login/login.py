#!/usr/bin/env python3
"""tty-btw login screen.

A small console greeter for kmscon: PAM authentication, user selection,
session selection, reboot/poweroff and a muted TUI modelled on greetd/tuigreet.
"""

from __future__ import annotations

import ctypes
import ctypes.util
import curses
import json
import os
import pwd
import signal
import subprocess
import sys
import time
import traceback
from pathlib import Path

LOGIN_STATE = Path("/var/lib/tty-btw/last-user")
LOGIN_LOG = Path("/var/log/tty-btw-login.log")
FISH = "/usr/bin/fish"

PAM_SUCCESS = 0
PAM_BUF_ERR = 5
PAM_PROMPT_ECHO_OFF = 1
PAM_PROMPT_ECHO_ON = 2
PAM_ERROR_MSG = 3
PAM_TEXT_INFO = 4
PAM_TTY = 3
PAM_RHOST = 4
PAM_ESTABLISH_CRED = 2
PAM_DELETE_CRED = 4

SESSIONS = (("Rice (tty-btw)", "rice"), ("Shell (fish)", "shell"))


def log(message: str) -> None:
    try:
        LOGIN_LOG.parent.mkdir(parents=True, exist_ok=True)
        with LOGIN_LOG.open("a", encoding="utf-8") as fh:
            fh.write(f"{time.strftime('%Y-%m-%d %H:%M:%S')} {message}\n")
    except Exception:
        pass


class PamMessage(ctypes.Structure):
    _fields_ = [("msg_style", ctypes.c_int), ("msg", ctypes.c_char_p)]


class PamResponse(ctypes.Structure):
    _fields_ = [("resp", ctypes.c_char_p), ("resp_retcode", ctypes.c_int)]


CONV = ctypes.CFUNCTYPE(
    ctypes.c_int,
    ctypes.c_int,
    ctypes.POINTER(ctypes.POINTER(PamMessage)),
    ctypes.POINTER(ctypes.POINTER(PamResponse)),
    ctypes.c_void_p,
)


class PamConv(ctypes.Structure):
    _fields_ = [("conv", CONV), ("appdata_ptr", ctypes.c_void_p)]


class PamAuth:
    def __init__(self, username: str, password: str):
        self.username = username
        self.password = password
        self.messages: list[str] = []
        self.handle = ctypes.c_void_p()
        name = ctypes.util.find_library("pam") or "libpam.so.0"
        self.lib = ctypes.CDLL(name)
        self.libc = ctypes.CDLL(None)
        self.libc.calloc.argtypes = [ctypes.c_size_t, ctypes.c_size_t]
        self.libc.calloc.restype = ctypes.c_void_p
        self.libc.strdup.argtypes = [ctypes.c_char_p]
        self.libc.strdup.restype = ctypes.c_void_p
        self.libc.free.argtypes = [ctypes.c_void_p]
        self.libc.free.restype = None
        self.lib.pam_start.argtypes = [
            ctypes.c_char_p,
            ctypes.c_char_p,
            ctypes.POINTER(PamConv),
            ctypes.POINTER(ctypes.c_void_p),
        ]
        self.lib.pam_start.restype = ctypes.c_int
        self.lib.pam_end.argtypes = [ctypes.c_void_p, ctypes.c_int]
        self.lib.pam_end.restype = ctypes.c_int
        self.lib.pam_authenticate.argtypes = [ctypes.c_void_p, ctypes.c_int]
        self.lib.pam_authenticate.restype = ctypes.c_int
        self.lib.pam_acct_mgmt.argtypes = [ctypes.c_void_p, ctypes.c_int]
        self.lib.pam_acct_mgmt.restype = ctypes.c_int
        self.lib.pam_set_item.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_void_p]
        self.lib.pam_set_item.restype = ctypes.c_int
        self.lib.pam_setcred.argtypes = [ctypes.c_void_p, ctypes.c_int]
        self.lib.pam_setcred.restype = ctypes.c_int
        self.lib.pam_open_session.argtypes = [ctypes.c_void_p, ctypes.c_int]
        self.lib.pam_open_session.restype = ctypes.c_int
        self.lib.pam_close_session.argtypes = [ctypes.c_void_p, ctypes.c_int]
        self.lib.pam_close_session.restype = ctypes.c_int
        self.lib.pam_strerror.argtypes = [ctypes.c_void_p, ctypes.c_int]
        self.lib.pam_strerror.restype = ctypes.c_char_p
        self.lib.pam_getenvlist.argtypes = [ctypes.c_void_p]
        self.lib.pam_getenvlist.restype = ctypes.POINTER(ctypes.c_void_p)

    def _conversation(self, num_msg, msg, response, _data):
        # libpam takes ownership of the response array and its strings and
        # frees them with free(). They must come from libc, not Python.
        raw = self.libc.calloc(num_msg, ctypes.sizeof(PamResponse))
        if not raw:
            return PAM_BUF_ERR
        responses = ctypes.cast(raw, ctypes.POINTER(PamResponse))
        for i in range(num_msg):
            item = msg[i].contents
            text = ""
            if item.msg_style == PAM_PROMPT_ECHO_OFF:
                text = self.password
            elif item.msg_style == PAM_PROMPT_ECHO_ON:
                text = self.username
            elif item.msg_style in (PAM_ERROR_MSG, PAM_TEXT_INFO):
                if item.msg:
                    self.messages.append(item.msg.decode("utf-8", "replace"))
            if text:
                responses[i].resp = ctypes.cast(self.libc.strdup(text.encode()), ctypes.c_char_p)
            responses[i].resp_retcode = 0
        response[0] = responses
        return PAM_SUCCESS

    def start(self) -> int:
        conv = CONV(self._conversation)
        self._conv = conv
        self._pam_conv = PamConv(conv, None)
        result = self.lib.pam_start(
            b"login", self.username.encode(), ctypes.byref(self._pam_conv), ctypes.byref(self.handle)
        )
        if result != PAM_SUCCESS:
            return result
        try:
            tty = os.ttyname(0).encode()
            self.lib.pam_set_item(self.handle, PAM_TTY, ctypes.cast(ctypes.c_char_p(tty), ctypes.c_void_p))
        except Exception:
            pass
        return PAM_SUCCESS

    def error(self, code: int) -> str:
        try:
            return self.lib.pam_strerror(self.handle, code).decode("utf-8", "replace")
        except Exception:
            return f"PAM error {code}"

    def authenticate(self) -> tuple[bool, str]:
        code = self.start()
        if code != PAM_SUCCESS:
            return False, self.error(code)
        code = self.lib.pam_authenticate(self.handle, 0)
        if code != PAM_SUCCESS:
            return False, self.error(code)
        code = self.lib.pam_acct_mgmt(self.handle, 0)
        if code != PAM_SUCCESS:
            return False, self.error(code)
        code = self.lib.pam_setcred(self.handle, PAM_ESTABLISH_CRED)
        if code != PAM_SUCCESS:
            return False, self.error(code)
        code = self.lib.pam_open_session(self.handle, 0)
        if code != PAM_SUCCESS:
            return False, self.error(code)
        return True, ""

    def environment(self) -> dict[str, str]:
        """Return the environment set by PAM modules such as pam_systemd."""
        result: dict[str, str] = {}
        try:
            env_list = self.lib.pam_getenvlist(self.handle)
        except Exception:
            return result
        if not env_list:
            return result
        index = 0
        while env_list[index]:
            raw = env_list[index]
            try:
                item = ctypes.string_at(raw).decode("utf-8", "replace")
            except Exception:
                item = ""
            if "=" in item:
                key, value = item.split("=", 1)
                result[key] = value
            self.libc.free(raw)
            index += 1
        self.libc.free(ctypes.cast(env_list, ctypes.c_void_p))
        return result

    def close(self) -> None:
        if not self.handle:
            return
        try:
            self.lib.pam_close_session(self.handle, 0)
        except Exception:
            pass
        try:
            self.lib.pam_setcred(self.handle, PAM_DELETE_CRED)
        except Exception:
            pass
        try:
            self.lib.pam_end(self.handle, 0)
        except Exception:
            pass
        self.handle = ctypes.c_void_p()


def users() -> list[str]:
    result = []
    for entry in pwd.getpwall():
        if 1000 <= entry.pw_uid < 60000 and "nologin" not in entry.pw_shell and entry.pw_shell != "/bin/false":
            result.append(entry.pw_name)
    return sorted(result)


def last_user(all_users: list[str]) -> str:
    try:
        value = LOGIN_STATE.read_text(encoding="utf-8").strip()
        if value in all_users:
            return value
    except OSError:
        pass
    return all_users[0] if all_users else ""


def save_user(name: str) -> None:
    try:
        LOGIN_STATE.parent.mkdir(parents=True, exist_ok=True)
        LOGIN_STATE.write_text(name + "\n", encoding="utf-8")
        log(f"saved last user {name}")
    except OSError as exc:
        log(f"could not save last user: {exc}")


class LoginUI:
    def __init__(self, screen):
        self.screen = screen
        self.users = users()
        self.user_idx = 0
        self.password = ""
        self.session_idx = 0
        self.focus = 0
        self.error = ""
        self.pending_power = ""
        self.last_minute = None
        self.dirty = True
        self._init_colors()
        if self.users:
            chosen = last_user(self.users)
            if chosen in self.users:
                self.user_idx = self.users.index(chosen)

    def _init_colors(self):
        self.pairs = {}
        if not curses.has_colors():
            return
        curses.start_color()
        try:
            curses.use_default_colors()
            bg = -1
        except curses.error:
            bg = curses.COLOR_BLACK
        specs = {
            "text": (curses.COLOR_WHITE, bg),
            "muted": (curses.COLOR_WHITE, bg),
            "accent": (curses.COLOR_CYAN, bg),
            "title": (curses.COLOR_MAGENTA, bg),
            "error": (curses.COLOR_RED, bg),
            "field": (curses.COLOR_WHITE, bg),
        }
        for index, (key, value) in enumerate(specs.items(), 1):
            try:
                curses.init_pair(index, value[0], value[1])
                self.pairs[key] = curses.color_pair(index)
            except curses.error:
                self.pairs[key] = 0

    def color(self, key):
        return self.pairs.get(key, 0)

    def put(self, y, x, text, attr=0):
        try:
            self.screen.addstr(y, x, text, attr)
        except curses.error:
            pass

    def draw(self):
        screen = self.screen
        screen.erase()
        h, w = screen.getmaxyx()
        if h < 20 or w < 62:
            self.put(0, 0, "Terminal too small for the tty-btw login", curses.A_BOLD)
            screen.refresh()
            return
        box_w = min(68, w - 4)
        box_h = 19
        top = max(1, (h - box_h) // 2)
        left = max(2, (w - box_w) // 2)
        right = left + box_w - 1
        inner = box_w - 2
        frame = self.color("muted")
        accent = self.color("accent")
        title = self.color("title")
        text = self.color("text")
        muted = self.color("muted") | curses.A_DIM

        # frame
        self.put(top, left, "╭" + "─" * inner + "╮", frame)
        for y in range(top + 1, top + box_h - 1):
            self.put(y, left, "│", frame)
            self.put(y, right, "│", frame)
        self.put(top + box_h - 1, left, "╰" + "─" * inner + "╯", frame)
        self.put(top, left + 2, " tty-btw ", title | curses.A_BOLD)
        clock = time.strftime("%a %d %b  %H:%M")
        self.put(top, right - len(clock) - 2, f" {clock} ", muted)

        logo = (
            "▀█▀ ▀█▀ ▀▄▀   █▄▄ ▀█▀ █ █",
            " █   █  █ █   █▄█  █  ▀▄▀",
            " ▀   ▀  ▀ ▀   ▀▀▀  ▀   ▀",
        )
        for i, line in enumerate(logo):
            self.put(top + 2 + i, left + (box_w - len(line)) // 2, line, accent)
        tagline = "a terminal-first rice"
        self.put(top + 6, left + (box_w - len(tagline)) // 2, tagline, muted)
        self.put(top + 7, left + 2, "─" * inner, muted)

        label_x = left + 4
        field_x = left + 15
        field_w = box_w - 19
        y = top + 9
        fields = [
            ("User", self.users[self.user_idx] if self.users else ""),
            ("Password", "*" * len(self.password)),
            ("Session", SESSIONS[self.session_idx][0]),
        ]
        for idx, (label, value) in enumerate(fields):
            selected = self.focus == idx
            color = text | (curses.A_REVERSE if selected else 0)
            self.put(y + idx, label_x, f"{label:<8}", self.color("muted") if not selected else accent | curses.A_BOLD)
            self.put(y + idx, field_x, " " + value.ljust(field_w - 2) + " ", color)

        buttons = [("Login", 3), ("Reboot", 4), ("Poweroff", 5)]
        button_y = top + 14
        x = left + 6
        for label, idx in buttons:
            selected = self.focus == idx
            label = f" {label} "
            self.put(button_y, x, label, self.color("accent") | (curses.A_REVERSE if selected else 0))
            x += len(label) + 3

        if self.pending_power:
            what = "Reboot" if self.pending_power == "reboot" else "Poweroff"
            self.put(button_y + 2, left + 4, f"{what}?  y/N", self.color("error") | curses.A_BOLD)
        elif self.error:
            self.put(button_y + 2, left + 4, self.error[: inner - 6], self.color("error"))
        else:
            self.put(button_y + 2, left + 4, "Tab/↑↓ move · Enter select · Esc clear", muted)

        self.put(top + box_h - 2, left + 4, "kmscon · PAM · muted", muted)
        screen.refresh()

    def cycle_user(self, delta):
        if self.users:
            self.user_idx = (self.user_idx + delta) % len(self.users)
            self.error = ""
            self.dirty = True

    def cycle_session(self, delta):
        self.session_idx = (self.session_idx + delta) % len(SESSIONS)
        self.dirty = True

    def attempt_login(self):
        if not self.users:
            self.error = "No login users"
            self.dirty = True
            return
        self.error = ""
        self.draw()
        self.put(1, 1, "Authenticating...", self.color("muted"))
        self.screen.refresh()
        log(f"auth attempt user={self.users[self.user_idx]}")
        auth = PamAuth(self.users[self.user_idx], self.password)
        ok, error = auth.authenticate()
        log(f"pam result ok={ok} error={error!r}")
        if not ok:
            auth.close()
            self.error = error or "Authentication failed"
            self.password = ""
            self.focus = 1
            self.dirty = True
            return
        save_user(self.users[self.user_idx])
        session = SESSIONS[self.session_idx][1]
        log(f"authentication ok for {self.users[self.user_idx]}, session={session}")
        curses.endwin()
        code = run_session_parent(self.users[self.user_idx], session, auth)
        auth.close()
        log(f"session finished code={code}")
        raise SystemExit(code)

    def power(self, action):
        self.pending_power = action
        self.dirty = True

    def confirm_power(self, yes):
        action = self.pending_power
        self.pending_power = ""
        self.dirty = True
        if yes and action:
            subprocess.run(["systemctl", action], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)

    def handle(self, key):
        if self.pending_power:
            self.confirm_power(key in (ord("y"), ord("Y")))
            return
        if key == curses.KEY_RESIZE:
            self.dirty = True
            return
        if key in (9,):  # Tab
            self.focus = (self.focus + 1) % 6
            self.dirty = True
            return
        if key in (curses.KEY_BTAB,):
            self.focus = (self.focus - 1) % 6
            self.dirty = True
            return
        if key in (curses.KEY_UP,):
            self.focus = (self.focus - 1) % 6
            self.dirty = True
            return
        if key in (curses.KEY_DOWN,):
            self.focus = (self.focus + 1) % 6
            self.dirty = True
            return
        if key == 27:  # Esc
            self.error = ""
            self.password = ""
            self.focus = 1
            self.dirty = True
            return
        if self.focus == 0:
            if key in (curses.KEY_LEFT, curses.KEY_RIGHT):
                self.cycle_user(-1 if key == curses.KEY_LEFT else 1)
            elif key in (10, 13, curses.KEY_ENTER):
                self.focus = 1
                self.dirty = True
        elif self.focus == 1:
            if key in (curses.KEY_BACKSPACE, 8, 127):
                self.password = self.password[:-1]
                self.dirty = True
            elif key in (10, 13, curses.KEY_ENTER):
                self.attempt_login()
            elif 32 <= key < 127:
                self.password += chr(key)
                self.dirty = True
        elif self.focus == 2:
            if key in (curses.KEY_LEFT, curses.KEY_RIGHT):
                self.cycle_session(-1 if key == curses.KEY_LEFT else 1)
            elif key in (10, 13, curses.KEY_ENTER):
                self.cycle_session(1)
        elif self.focus == 3 and key in (10, 13, curses.KEY_ENTER):
            self.attempt_login()
        elif self.focus == 4 and key in (10, 13, curses.KEY_ENTER):
            self.power("reboot")
        elif self.focus == 5 and key in (10, 13, curses.KEY_ENTER):
            self.power("poweroff")

    def run(self):
        while True:
            if self.dirty:
                self.draw()
                self.dirty = False
            self.screen.timeout(500)
            key = self.screen.getch()
            if key == -1:
                minute = time.strftime("%H:%M")
                if minute != self.last_minute:
                    self.last_minute = minute
                    self.dirty = True
                continue
            self.handle(key)


def run_session(username: str, session: str, auth: PamAuth) -> int:
    try:
        entry = pwd.getpwnam(username)
    except KeyError:
        return 1
    try:
        os.initgroups(username, entry.pw_gid)
        os.setgid(entry.pw_gid)
        os.setuid(entry.pw_uid)
    except OSError as exc:
        log(f"drop privileges failed: {exc}")
        return 1
    try:
        os.chdir(entry.pw_dir)
    except OSError:
        os.chdir("/")
    env = os.environ.copy()
    env.update(auth.environment())
    env.update(
        {
            "HOME": entry.pw_dir,
            "USER": username,
            "LOGNAME": username,
            "SHELL": entry.pw_shell,
            "PATH": "/usr/local/bin:/usr/bin:/bin",
            "XDG_SESSION_TYPE": "tty",
            "XDG_SESSION_CLASS": "user",
            "XDG_SEAT": "seat0",
            "XDG_VTNR": "1",
        }
    )
    tty_btw = Path(entry.pw_dir) / ".local/share/tty-btw/current/bin/tty-btw"
    if session == "shell":
        env["TTY_BTW_NO_AUTOSTART"] = "1"
        cmd = [FISH, "-l"] if os.path.exists(FISH) else [entry.pw_shell or "/bin/sh", "-l"]
    elif tty_btw.is_file():
        cmd = [str(tty_btw)]
    else:
        cmd = [FISH, "-l"] if os.path.exists(FISH) else [entry.pw_shell or "/bin/sh", "-l"]
    try:
        os.execvpe(cmd[0], cmd, env)
    except OSError as exc:
        log(f"exec {cmd[0]} failed: {exc}")
        return 1
    return 0


def run_session_parent(username: str, session: str, auth: PamAuth) -> int:
    log(f"starting session {username} {session}")
    pid = os.fork()
    if pid == 0:
        try:
            signal.signal(signal.SIGINT, signal.SIG_DFL)
            signal.signal(signal.SIGTERM, signal.SIG_DFL)
            code = run_session(username, session, auth)
            os._exit(code)
        except BaseException:
            log(traceback.format_exc())
            os._exit(127)
    _, status = os.waitpid(pid, 0)
    if os.WIFEXITED(status):
        code = os.WEXITSTATUS(status)
    else:
        code = 1
    log(f"child status={status} code={code}")
    return code


def main() -> int:
    log(f"login start uid={os.getuid()} euid={os.geteuid()}")
    if not users():
        log("no users")
        return 1
    os.environ.setdefault("XDG_SESSION_TYPE", "tty")
    os.environ.setdefault("XDG_SEAT", "seat0")
    try:
        screen = curses.initscr()
        curses.noecho()
        curses.cbreak()
        screen.keypad(True)
        curses.curs_set(0)
        ui = LoginUI(screen)
        ui.run()
    except SystemExit:
        raise
    except BaseException:
        log(traceback.format_exc())
        try:
            curses.endwin()
        except Exception:
            pass
        return 1
    finally:
        try:
            curses.endwin()
        except Exception:
            pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
