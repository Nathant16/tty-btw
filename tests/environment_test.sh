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

"$ROOT/bin/btw-status" | grep -q 'CPU'
"$ROOT/bin/btw-status" | grep -q 'RAM'
"$ROOT/bin/btw-help" | grep -q 'Workspaces'
test -z "$(TMUX= "$ROOT/bin/btw-workspaces")"

set +e
"$ROOT/bin/btw-workspace" >/dev/null 2>&1
workspace_rc=$?
set -e
test "$workspace_rc" -eq 2

if command -v tmux >/dev/null 2>&1; then
    SOCKET="tty-btw-env-test-$$"
    trap 'tmux -L "$SOCKET" kill-server >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT

    PATH="$ROOT/bin:$PATH" tmux -L "$SOCKET" -f "$ROOT/config/tmux/tty-btw.conf" new-session -d -s test
    tmux -L "$SOCKET" show-options -g status-left | grep -q 'btw-workspaces'
    tmux -L "$SOCKET" show-options -g status-right | grep -q 'btw-status'
    tmux -L "$SOCKET" list-keys -T root | grep -q 'M-1.*btw-workspace 1'
    tmux -L "$SOCKET" list-keys -T prefix | grep -q 'btw-launch'
    tmux -L "$SOCKET" list-keys -T prefix | grep -q 'btw-control'
fi

echo "environment: ok"
