#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/home/.config/fish/conf.d" "$TMP/home/.local/bin"

cat > "$TMP/bin/tmux" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$TMUX_LOG"
exit 0
EOF
chmod +x "$TMP/bin/tmux"
export PATH="$TMP/bin:$PATH"
export TMUX_LOG="$TMP/tmux.log"
export HOME="$TMP/home"
export XDG_CONFIG_HOME="$TMP/home/.config"
export XDG_STATE_HOME="$TMP/home/.local/state"

ln -s "$ROOT/bin/tty-btw" "$TMP/home/.local/bin/tty-btw"
test "$("$TMP/home/.local/bin/tty-btw" version)" = "$(cat "$ROOT/version.txt")"
"$TMP/home/.local/bin/tty-btw" >/dev/null
grep -q -- '-f .*config/tmux/tty-btw.conf new-session -A -s main' "$TMUX_LOG"

echo "launcher: ok"
