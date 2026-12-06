#!/usr/bin/env bash

# Version and snapshot metadata helpers. All paths come from the caller
# (install.sh or step_runner.sh) so this file stays side-effect free.

source_version() {
    local root="${1:-$SOURCE_ROOT}"
    local value=""
    if [ -f "$root/version.txt" ]; then
        value="$(tr -d '\r\n' < "$root/version.txt")"
    fi
    printf '%s\n' "${value:-0.0.0-local}"
}

source_commit() {
    local root="${1:-$SOURCE_ROOT}"
    if [ -d "$root/.git" ] && command -v git >/dev/null 2>&1; then
        git -C "$root" rev-parse --short HEAD 2>/dev/null || printf 'local\n'
        return 0
    fi
    printf 'local\n'
}

source_dirty_suffix() {
    local root="${1:-$SOURCE_ROOT}"
    if [ -d "$root/.git" ] && command -v git >/dev/null 2>&1; then
        if ! git -C "$root" diff --quiet 2>/dev/null || ! git -C "$root" diff --cached --quiet 2>/dev/null; then
            printf '%s\n' "-dirty"
        fi
    fi
}

snapshot_id_for() {
    local version="$1" commit="$2" dirty="${3:-}"
    printf '%s-%s%s\n' "$version" "$commit" "$dirty"
}

get_installed_version() {
    if [ -f "$STATE_DIR/version" ]; then
        awk -F= '/^TTY_BTW_VERSION=/{gsub(/"/, "", $2); print $2}' "$STATE_DIR/version"
    fi
}

get_installed_commit() {
    if [ -f "$STATE_DIR/version" ]; then
        awk -F= '/^TTY_BTW_COMMIT=/{gsub(/"/, "", $2); print $2}' "$STATE_DIR/version"
    fi
}

get_installed_snapshot() {
    if [ -f "$STATE_DIR/version" ]; then
        awk -F= '/^TTY_BTW_SNAPSHOT=/{gsub(/"/, "", $2); print $2}' "$STATE_DIR/version"
    fi
}

write_version_state() {
    local version="${1:-$TARGET_VERSION}"
    local commit="${2:-$TARGET_COMMIT}"
    local snapshot="${3:-$SNAPSHOT_ID}"
    local profile="${4:-${TTY_BTW_PROFILE:-vt16}}"
    local keyboard_layout="${5:-${TTY_BTW_KEYBOARD_LAYOUT:-us,ru}}"
    local keyboard_toggle="${6:-${TTY_BTW_KEYBOARD_TOGGLE:-alt_shift}}"
    local login_manager="${7:-${TTY_BTW_LOGIN_MANAGER:-none}}"

    mkdir -p "$STATE_DIR"
    local tmp="${STATE_DIR}/version.tmp.$$"
    cat > "$tmp" <<EOF
TTY_BTW_VERSION="$version"
TTY_BTW_COMMIT="$commit"
TTY_BTW_SNAPSHOT="$snapshot"
TTY_BTW_PROFILE="$profile"
TTY_BTW_KEYBOARD_LAYOUT="$keyboard_layout"
TTY_BTW_KEYBOARD_TOGGLE="$keyboard_toggle"
TTY_BTW_LOGIN_MANAGER="$login_manager"
TTY_BTW_INSTALLED_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
EOF
    mv -f "$tmp" "$STATE_DIR/version"
}

snapshot_meta_get() {
    local root="$1"
    local key="$2"
    local fallback="${3:-}"
    python3 - "$root/.tty-btw.json" "$key" "$fallback" <<'PY'
import json
import sys

path, key, fallback = sys.argv[1], sys.argv[2], sys.argv[3]
try:
    with open(path, encoding="utf-8") as fh:
        value = json.load(fh).get(key)
    print(value if value is not None else fallback)
except Exception:
    print(fallback)
PY
}
