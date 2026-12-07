#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
CONF="$ROOT/config/tmux/tty-btw.conf"

if ! command -v tmux >/dev/null 2>&1; then
    echo "tmux config: skipped (tmux is not installed)"
    exit 0
fi

SOCKET="tty-btw-test-$$"
trap 'tmux -L "$SOCKET" kill-server >/dev/null 2>&1 || true' EXIT

tmux -L "$SOCKET" -f "$CONF" new-session -d -s test
tmux -L "$SOCKET" list-sessions | grep -q '^test:'
tmux -L "$SOCKET" show-options -g prefix | grep -q 'C-a'
tmux -L "$SOCKET" show-options -g status-left | grep -q 'btw-panel'
tmux -L "$SOCKET" show-options -g prefix2 | grep -q 'C-Space'
tmux -L "$SOCKET" list-keys -T prefix | grep -q 'F7'
tmux -L "$SOCKET" show-hooks -g | grep -q 'client-session-changed'
if command -v fish >/dev/null 2>&1; then
    tmux -L "$SOCKET" show-options -g default-shell | grep -q fish
fi

echo "tmux config: ok"
