#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

for script in "$ROOT"/bin/btw-*; do
    bash -n "$script"
done

mkdir -p "$TMP/runtime"
export XDG_RUNTIME_DIR="$TMP/runtime"
printf 'xkb-layout=us,ru\n' > "$TMP/kmscon.conf"
export TTY_BTW_KMS_CONF="$TMP/kmscon.conf"

"$ROOT/bin/btw-status" | grep -q 'CPU'
"$ROOT/bin/btw-status" | grep -q 'RAM'
"$ROOT/bin/btw-status" | grep -q 'US/RU'
printf 'RU\n' > "$TMP/layout"
TTY_BTW_LAYOUT_FILE="$TMP/layout" "$ROOT/bin/btw-status" | grep -q 'RU'
printf '' > "$TMP/layout"
TTY_BTW_LAYOUT_FILE="$TMP/layout" "$ROOT/bin/btw-status" | grep -q 'US/RU'
"$ROOT/bin/btw-help" | grep -q 'Workspaces'
"$ROOT/bin/btw-help" | grep -q 'Ctrl+Space'
test -z "$(TMUX= "$ROOT/bin/btw-workspaces")"

mkdir -p "$TMP/fakebin"
cat > "$TMP/fakebin/tmux" <<'FAKE'
#!/bin/sh
case "$*" in
    *list-sessions*) printf 'main\nws2\nws3\n' ;;
    *client_width*) printf '80\n' ;;
    *display-message*"-t"*"%2"*"#S"*) printf 'ws2\n' ;;
    *list-clients*) printf 'ws2\n' ;;
    *display-message*"#S"*) printf 'main\n' ;;
esac
FAKE
chmod +x "$TMP/fakebin/tmux"
TMUX=fake TMUX_PANE=%2 PATH="$ROOT/bin:$TMP/fakebin:$PATH" "$ROOT/bin/btw-workspaces" | grep -q '\[2\]'
TMUX=fake PATH="$ROOT/bin:$TMP/fakebin:$PATH" "$ROOT/bin/btw-workspaces" | grep -q '\[2\]'

panel="$(TMUX=fake TMUX_PANE=%2 PATH="$ROOT/bin:$TMP/fakebin:$PATH" "$ROOT/bin/btw-panel")"
printf '%s' "$panel" | grep -q 'CPU'
printf '%s' "$panel" | grep -q 'RAM'
printf '%s' "$panel" | grep -q 'US/RU'
python3 - "$panel" <<'PY2'
import re
import sys
line = sys.argv[1]
match = re.search(r'\d\d:\d\d', line)
assert match, line
assert len(line) == 80, len(line)
center = (len(line) - 5) // 2
assert abs(match.start() - center) <= 1, (match.start(), center, line)
PY2

set +e
"$ROOT/bin/btw-workspace" >/dev/null 2>&1
workspace_rc=$?
set -e
test "$workspace_rc" -eq 2

if command -v tmux >/dev/null 2>&1; then
    SOCKET="tty-btw-env-test-$$"
    trap 'tmux -L "$SOCKET" kill-server >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT

    PATH="$ROOT/bin:$PATH" tmux -L "$SOCKET" -f "$ROOT/config/tmux/tty-btw.conf" new-session -d -s test
    tmux -L "$SOCKET" show-options -g status-left | grep -q 'btw-panel'
    tmux -L "$SOCKET" show-options -g prefix2 | grep -q 'C-Space'
    tmux -L "$SOCKET" list-keys -T root | grep -q 'M-1.*btw-workspace 1'
    tmux -L "$SOCKET" list-keys -T prefix | grep -q 'btw-launch'
    tmux -L "$SOCKET" list-keys -T prefix | grep -q 'btw-control'
    tmux -L "$SOCKET" list-keys -T prefix | grep -q 'F7'
    tmux -L "$SOCKET" list-keys -T prefix | grep -q 'F9.*btw-launch --pane'
    tmux -L "$SOCKET" show-hooks -g | grep -q 'client-session-changed'
fi

echo "environment: ok"
