#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
# shellcheck source=/dev/null
source "$ROOT/install/modules/login.sh"

tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT

login_render_config "/tmp/my rice/tty-btw" "$tmp"

grep -q '^vt = 1$' "$tmp"
grep -q '^\[default_session\]$' "$tmp"
grep -q '^user = "greeter"$' "$tmp"
grep -Fq "command = \"tuigreet --time --remember --cmd '/tmp/my rice/tty-btw'\"" "$tmp"

echo "greetd config render: ok"
