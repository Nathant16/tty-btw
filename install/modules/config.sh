#!/usr/bin/env bash

# settings.json is the only user-owned state file. It is created once and
# never overwritten wholesale on update.

settings_file() {
    printf '%s/settings.json\n' "$CONFIG_DIR"
}

settings_init() {
    mkdir -p "$CONFIG_DIR"
    local path
    path="$(settings_file)"
    python3 - "$path" <<'PY'
import json
import os
import sys

path = sys.argv[1]
defaults = {
    "profile": "vt16",
    "theme": {"activePreset": ""},
    "keyboard": {"layout": "us,ru", "toggle": "alt_shift"},
    "login": {"manager": "none"},
}

data = {}
if os.path.isfile(path):
    try:
        with open(path, encoding="utf-8") as fh:
            data = json.load(fh)
    except (OSError, ValueError):
        data = {}

def merge(dst, src):
    for key, value in src.items():
        if key not in dst:
            dst[key] = value
        elif isinstance(dst[key], dict) and isinstance(value, dict):
            merge(dst[key], value)

if not isinstance(data, dict):
    data = {}
merge(data, defaults)
tmp = path + ".tmp"
with open(tmp, "w", encoding="utf-8") as fh:
    json.dump(data, fh, ensure_ascii=False, indent=2)
    fh.write("\n")
os.replace(tmp, path)
PY
}

settings_get() {
    local key="$1"
    local fallback="${2:-}"
    python3 - "$(settings_file)" "$key" "$fallback" <<'PY'
import json
import sys

path, key, fallback = sys.argv[1], sys.argv[2], sys.argv[3]
try:
    with open(path, encoding="utf-8") as fh:
        node = json.load(fh)
    for part in key.split("."):
        node = node[part]
    print(node)
except Exception:
    print(fallback)
PY
}

settings_set() {
    local key="$1"
    local value="$2"
    mkdir -p "$CONFIG_DIR"
    python3 - "$(settings_file)" "$key" "$value" <<'PY'
import json
import os
import sys

path, key, value = sys.argv[1], sys.argv[2], sys.argv[3]
try:
    with open(path, encoding="utf-8") as fh:
        data = json.load(fh)
except Exception:
    data = {}
if not isinstance(data, dict):
    data = {}

node = data
parts = key.split(".")
for part in parts[:-1]:
    child = node.get(part)
    if not isinstance(child, dict):
        child = {}
        node[part] = child
    node = child
node[parts[-1]] = value

tmp = path + ".tmp"
with open(tmp, "w", encoding="utf-8") as fh:
    json.dump(data, fh, ensure_ascii=False, indent=2)
    fh.write("\n")
os.replace(tmp, path)
PY
}

settings_apply_preferences() {
    settings_init
    settings_set "profile" "${TTY_BTW_PROFILE:-vt16}"
    settings_set "keyboard.layout" "${TTY_BTW_KEYBOARD_LAYOUT:-us,ru}"
    settings_set "keyboard.toggle" "${TTY_BTW_KEYBOARD_TOGGLE:-alt_shift}"
    settings_set "login.manager" "${TTY_BTW_LOGIN_MANAGER:-none}"
}
