#!/usr/bin/env bash

# Optional greetd integration. Nothing here runs unless the user passes
# --enable-login or --disable-login. Packages are never installed here.

GREETD_CONFIG_DIR="${TTY_BTW_GREETD_DIR:-${GREETD_CONFIG_DIR:-/etc/greetd}}"
GREETD_CONFIG="$GREETD_CONFIG_DIR/config.toml"
GREETD_BACKUP="$GREETD_CONFIG.tty-btw.bak"
STATE_DIR="${STATE_DIR:-${TTY_BTW_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/tty-btw}}"
PREFIX="${PREFIX:-${TTY_BTW_PREFIX:-${XDG_DATA_HOME:-$HOME/.local/share}/tty-btw}}"
LOGIN_STATE="$STATE_DIR/login.json"
LOGIN_COMMAND="${TTY_BTW_LOGIN_COMMAND:-}"

login_sudo() {
    if [ "$(id -u)" -eq 0 ]; then
        "$@"
    else
        sudo "$@"
    fi
}

login_sudo_ready() {
    if [ "$(id -u)" -eq 0 ]; then
        return 0
    fi
    if ! command -v sudo >/dev/null 2>&1; then
        return 1
    fi
    if login_sudo -n true 2>/dev/null; then
        return 0
    fi
    login_sudo -v
}

login_current_dm() {
    local dm
    if ! command -v systemctl >/dev/null 2>&1; then
        return 0
    fi
    for dm in sddm gdm lightdm ly greetd; do
        if systemctl is-enabled "$dm.service" >/dev/null 2>&1; then
            printf '%s\n' "$dm"
            return 0
        fi
    done
    return 0
}

login_default_command() {
    if [ -x "$PREFIX/current/bin/tty-btw" ]; then
        printf '%s\n' "$PREFIX/current/bin/tty-btw"
    fi
}

login_resolve_command() {
    if [ -n "$LOGIN_COMMAND" ]; then
        printf '%s\n' "$LOGIN_COMMAND"
        return 0
    fi
    local cmd
    cmd="$(login_default_command)"
    if [ -n "$cmd" ]; then
        printf '%s\n' "$cmd"
        return 0
    fi
    return 1
}

login_missing_packages() {
    local missing=()
    if ! command -v greetd >/dev/null 2>&1 || [ ! -d "$GREETD_CONFIG_DIR" ]; then
        missing+=("greetd")
    fi
    command -v tuigreet >/dev/null 2>&1 || missing+=("greetd-tuigreet")
    if [ ${#missing[@]} -gt 0 ]; then
        printf '%s\n' "${missing[*]}"
        return 0
    fi
    return 1
}

login_preflight() {
    local failed=0
    local missing
    missing="$(login_missing_packages || true)"
    if [ -n "$missing" ]; then
        printf '[ FAILED ] missing packages: %s\n' "$missing"
        printf '           install them or rerun without --no-packages\n'
        failed=1
    fi

    if ! login_resolve_command >/dev/null; then
        printf '[ FAILED ] no login command: install the rice launcher or pass --login-command\n'
        failed=1
    fi

    local dm
    dm="$(login_current_dm)"
    if [ -n "$dm" ] && [ "$dm" != "greetd" ] && [ "${REPLACE_DM:-0}" != "1" ]; then
        printf '[ FAILED ] %s is enabled; rerun with --replace-display-manager to disable it\n' "$dm"
        printf '           or disable it manually: sudo systemctl disable %s.service\n' "$dm"
        failed=1
    fi
    return "$failed"
}

login_plan() {
    local dm
    dm="$(login_current_dm)"
    printf '  action:   enable greetd at boot\n'
    printf '  command:  %s\n' "$(login_resolve_command 2>/dev/null || printf '(not set)')"
    printf '  current:  %s\n' "${dm:-none}"
    local missing
    missing="$(login_missing_packages || true)"
    if [ -n "$missing" ]; then
        printf '  greetd:   missing packages: %s\n' "$missing"
    else
        printf '  greetd:   installed\n'
    fi
    if [ -n "$dm" ] && [ "$dm" != "greetd" ] && [ "${REPLACE_DM:-0}" != "1" ]; then
        printf '  note:     --replace-display-manager is required to disable %s\n' "$dm"
    fi
}

login_write_state() {
    local previous_manager="$1"
    local previous_enabled="$2"
    local command="$3"
    mkdir -p "$STATE_DIR"
    python3 - "$LOGIN_STATE" "$previous_manager" "$previous_enabled" "$command" <<'PY'
import json
import os
import sys
import time

path, previous, enabled, command = sys.argv[1:]
payload = {
    "manager": "greetd",
    "previous_manager": previous,
    "previous_enabled": enabled == "1",
    "command": command,
    "configured_at": int(time.time()),
}
tmp = path + ".tmp"
with open(tmp, "w", encoding="utf-8") as fh:
    json.dump(payload, fh, indent=2, sort_keys=True)
    fh.write("\n")
os.replace(tmp, path)
PY
}

login_read_previous() {
    python3 - "$LOGIN_STATE" <<'PY'
import json
import sys

try:
    data = json.load(open(sys.argv[1], encoding="utf-8"))
except Exception:
    print("\n0")
    raise SystemExit(0)
print(data.get("previous_manager", ""))
print("1" if data.get("previous_enabled") else "0")
PY
}

login_render_config() {
    local command="$1"
    local dest="$2"
    python3 - "$command" "$dest" <<'PY'
import json
import shlex
import sys

command, dest = sys.argv[1], sys.argv[2]
greeter = f"tuigreet --time --remember --cmd {shlex.quote(command)}"
with open(dest, "w", encoding="utf-8") as fh:
    fh.write("[terminal]\n")
    fh.write("vt = 1\n\n")
    fh.write("[default_session]\n")
    fh.write("command = " + json.dumps(greeter) + "\n")
    fh.write('user = "greeter"\n')
PY
}

login_configure_greetd() {
    if ! login_preflight; then
        die "greetd setup is not ready; system login was not changed"
    fi

    local command dm previous_manager previous_enabled
    command="$(login_resolve_command)"
    dm="$(login_current_dm)"
    previous_manager=""
    previous_enabled=0
    if [ -f "$LOGIN_STATE" ]; then
        {
            read -r previous_manager
            read -r previous_enabled
        } < <(login_read_previous)
    elif [ -n "$dm" ] && [ "$dm" != "greetd" ]; then
        previous_manager="$dm"
        previous_enabled=1
    fi

    if ! login_sudo_ready; then
        die "sudo is required for greetd setup"
    fi

    if [ -f "$GREETD_CONFIG" ] && [ ! -f "$GREETD_BACKUP" ]; then
        login_sudo cp -a "$GREETD_CONFIG" "$GREETD_BACKUP"
        ok "backed up $GREETD_CONFIG"
    fi

    local tmp
    tmp="$(mktemp)"
    login_render_config "$command" "$tmp"
    login_sudo install -Dm644 "$tmp" "$GREETD_CONFIG"
    rm -f "$tmp"
    ok "wrote $GREETD_CONFIG"

    login_write_state "$previous_manager" "$previous_enabled" "$command"
    ok "saved login state to $LOGIN_STATE"

    login_sudo systemctl enable greetd.service
    ok "greetd will start at boot"

    if [ "$previous_enabled" = "1" ] && [ -n "$previous_manager" ] && [ "$previous_manager" != "greetd" ]; then
        login_sudo systemctl disable "$previous_manager.service"
        ok "disabled $previous_manager.service (current session is left running)"
    fi

    warn "greetd is enabled for the next boot; it was not started now"
    warn "to test it after logout: sudo systemctl start greetd.service"
}

login_disable_greetd() {
    if ! command -v systemctl >/dev/null 2>&1; then
        die "systemctl is required for greetd setup"
    fi
    if ! login_sudo_ready; then
        die "sudo is required to disable greetd"
    fi

    local previous_manager previous_enabled
    {
        read -r previous_manager
        read -r previous_enabled
    } < <(login_read_previous)

    login_sudo systemctl disable greetd.service 2>/dev/null || true
    ok "greetd is disabled at boot"

    if [ -n "$previous_manager" ] && [ "$previous_enabled" = "1" ]; then
        login_sudo systemctl enable "$previous_manager.service"
        ok "restored $previous_manager.service"
    fi

    if [ -f "$GREETD_BACKUP" ]; then
        login_sudo cp -a "$GREETD_BACKUP" "$GREETD_CONFIG"
        ok "restored the previous greetd config"
    fi

    rm -f "$LOGIN_STATE"
    warn "the current session was not changed; reboot or log in again to use the restored manager"
}

login_status() {
    if command -v greetd >/dev/null 2>&1; then
        ok "greetd is installed"
    else
        warn "greetd is not installed"
    fi
    if command -v tuigreet >/dev/null 2>&1; then
        ok "tuigreet is installed"
    else
        warn "tuigreet is not installed (package greetd-tuigreet)"
    fi
    if command -v systemctl >/dev/null 2>&1; then
        local dm
        dm="$(login_current_dm)"
        if [ "$dm" = "greetd" ]; then
            ok "greetd is enabled at boot"
        elif [ -n "$dm" ]; then
            warn "current display manager: $dm (greetd is not enabled)"
        else
            warn "no display manager is enabled"
        fi
    fi
    if [ -f "$LOGIN_STATE" ]; then
        ok "login state: $LOGIN_STATE"
    fi
    if [ -f "$GREETD_CONFIG" ]; then
        ok "config: $GREETD_CONFIG"
    fi
}
