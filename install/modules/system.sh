#!/usr/bin/env bash

# System-level configuration owned by the installer. Every change is
# idempotent and keeps a backup. --no-system skips this module for tests.

VCONSOLE_FILE="${TTY_BTW_VCONSOLE:-/etc/vconsole.conf}"
VCONSOLE_BACKUP="${VCONSOLE_FILE}.tty-btw.bak"
CONSOLE_FONT="${TTY_BTW_CONSOLE_FONT:-tty-btw-16}"
CONSOLEFONTS_DIR="${TTY_BTW_CONSOLEFONTS_DIR:-/usr/share/kbd/consolefonts}"
BUNDLED_FONT="${TTY_BTW_BUNDLED_FONT:-${SOURCE_ROOT:-.}/assets/fonts/tty-btw-16.psf.gz}"

system_sudo() {
    if [ "$(id -u)" -eq 0 ]; then
        "$@"
    else
        sudo "$@"
    fi
}

system_sudo_ready() {
    if [ "$(id -u)" -eq 0 ]; then
        return 0
    fi
    if ! command -v sudo >/dev/null 2>&1; then
        return 1
    fi
    if system_sudo -n true 2>/dev/null; then
        return 0
    fi
    system_sudo -v
}

system_vconsole_set() {
    local key="$1"
    local value="$2"
    VCONSOLE_FILE="$VCONSOLE_FILE" VCONSOLE_KEY="$key" VCONSOLE_VALUE="$value" \
        python3 - <<'PY'
import os
import re

path = os.environ["VCONSOLE_FILE"]
key = os.environ["VCONSOLE_KEY"]
value = os.environ["VCONSOLE_VALUE"]
try:
    with open(path, encoding="utf-8") as fh:
        lines = fh.readlines()
except OSError:
    lines = []

pattern = re.compile(r"^\s*" + re.escape(key) + r"=")
found = False
out = []
for line in lines:
    if pattern.match(line):
        out.append(f"{key}={value}\n")
        found = True
    else:
        out.append(line)
if not found:
    if out and not out[-1].endswith("\n"):
        out[-1] += "\n"
    out.append(f"{key}={value}\n")
with open(path, "w", encoding="utf-8") as fh:
    fh.writelines(out)
PY
}

system_configure_console() {
    if [ "${NO_SYSTEM:-0}" = "1" ]; then
        printf '[ WARN ] skipping /etc configuration (--no-system)\n'
        return 0
    fi

    local font_file="$CONSOLEFONTS_DIR/$CONSOLE_FONT.psf.gz"
    local font_changed=0

    if [ "$CONSOLE_FONT" = "tty-btw-16" ] && [ -f "$BUNDLED_FONT" ]; then
        if ! cmp -s "$BUNDLED_FONT" "$font_file" 2>/dev/null; then
            if ! system_sudo_ready; then
                printf '[ FAILED ] sudo is required to install the console font\n' >&2
                return 1
            fi
            system_sudo install -Dm644 "$BUNDLED_FONT" "$font_file"
            printf '[ OK ] installed %s\n' "$font_file"
            font_changed=1
        fi
    fi

    if [ ! -f "$font_file" ]; then
        printf '[ FAILED ] console font not found: %s\n' "$font_file" >&2
        printf '           install terminus-font or choose --console-font\n' >&2
        return 1
    fi

    if [ "$font_changed" -eq 0 ] && [ -f "$VCONSOLE_FILE" ] && grep -qx "FONT=$CONSOLE_FONT" "$VCONSOLE_FILE"; then
        printf '[ OK ] console font already configured: %s\n' "$CONSOLE_FONT"
        return 0
    fi

    if ! system_sudo_ready; then
        printf '[ FAILED ] sudo is required to configure the console font\n' >&2
        return 1
    fi

    local tmp
    tmp="$(mktemp)"
    cp -a "$VCONSOLE_FILE" "$tmp" 2>/dev/null || : > "$tmp"
    if [ -f "$VCONSOLE_FILE" ] && [ ! -f "$VCONSOLE_BACKUP" ]; then
        system_sudo cp -a "$VCONSOLE_FILE" "$VCONSOLE_BACKUP"
        printf '[ OK ] backed up %s\n' "$VCONSOLE_BACKUP"
    fi

    VCONSOLE_FILE="$tmp" system_vconsole_set FONT "$CONSOLE_FONT"
    system_sudo install -Dm644 "$tmp" "$VCONSOLE_FILE"
    rm -f "$tmp"
    printf '[ OK ] console font %s -> %s\n' "$CONSOLE_FONT" "$VCONSOLE_FILE"

    if command -v setfont >/dev/null 2>&1; then
        if system_sudo setfont -C /dev/tty1 "$CONSOLE_FONT" 2>/dev/null; then
            printf '[ OK ] applied console font to tty1\n'
        else
            printf '[ WARN ] could not apply %s to tty1; reboot will load it\n' "$CONSOLE_FONT"
        fi
    fi
}

system_plan_console() {
    if [ "${NO_SYSTEM:-0}" = "1" ]; then
        printf '  /etc:     skipped (--no-system)\n'
        return 0
    fi
    local font_file="$CONSOLEFONTS_DIR/$CONSOLE_FONT.psf.gz"
    printf '  /etc:     console font %s\n' "$CONSOLE_FONT"
    if [ -f "$font_file" ]; then
        printf '            font file present\n'
    elif [ "$CONSOLE_FONT" = "tty-btw-16" ] && [ -f "$BUNDLED_FONT" ]; then
        printf '            bundled font will be installed\n'
    else
        printf '            font file missing: %s\n' "$font_file"
    fi
    if [ -f "$VCONSOLE_FILE" ]; then
        printf '            vconsole: %s\n' "$VCONSOLE_FILE"
    fi
}
