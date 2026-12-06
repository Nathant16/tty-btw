#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/bin" "$TMP/home" "$TMP/etc/greetd" "$TMP/etc/console" "$TMP/fonts"
printf 'original-config\n' > "$TMP/etc/greetd/config.toml"
printf 'KEYMAP=us\nFONT=default\n' > "$TMP/etc/console/vconsole.conf"
: > "$TMP/fonts/ter-132n.psf.gz"

cat > "$TMP/bin/pacman" <<'EOF'
#!/usr/bin/env bash
if [ "$1" = "-T" ]; then
    shift
    printf '%s\n' "$@"
    exit 1
fi
printf '%s\n' "$*" >> "$PACMAN_LOG"
exit 0
EOF
cat > "$TMP/bin/sudo" <<'EOF'
#!/usr/bin/env bash
if [ "$1" = "-v" ]; then
    exit 0
fi
if [ "$1" = "-n" ]; then
    shift
    exec "$@"
fi
exec "$@"
EOF
cat > "$TMP/bin/systemctl" <<'EOF'
#!/usr/bin/env bash
echo "$*" >> "$SYSTEMCTL_LOG"
if [ "$1" = "is-enabled" ]; then
    case "$2" in
        sddm.service) exit 0 ;;
        *) exit 1 ;;
    esac
fi
exit 0
EOF
printf '#!/usr/bin/env bash\nexit 0\n' > "$TMP/bin/greetd"
printf '#!/usr/bin/env bash\nexit 0\n' > "$TMP/bin/tuigreet"
printf '#!/usr/bin/env bash\nexit 0\n' > "$TMP/bin/tmux"
printf '#!/usr/bin/env bash\nexit 0\n' > "$TMP/bin/fish"
printf '#!/usr/bin/env bash\necho "$*" >> "$SETFONT_LOG"\nexit 0\n' > "$TMP/bin/setfont"
chmod +x "$TMP/bin/"*

export PATH="$TMP/bin:$PATH"
export HOME="$TMP/home"
export XDG_CONFIG_HOME="$TMP/home/.config"
export XDG_STATE_HOME="$TMP/home/.local/state"
export XDG_DATA_HOME="$TMP/home/.local/share"
export XDG_CACHE_HOME="$TMP/home/.cache"
export PACMAN_LOG="$TMP/pacman.log"
export SYSTEMCTL_LOG="$TMP/systemctl.log"
export GREETD_CONFIG_DIR="$TMP/etc/greetd"
export TTY_BTW_VCONSOLE="$TMP/etc/console/vconsole.conf"
export TTY_BTW_CONSOLEFONTS_DIR="$TMP/fonts"
export TTY_BTW_CONSOLE_FONT="ter-132n"
export SETFONT_LOG="$TMP/setfont.log"

bash "$ROOT/install/install.sh" \
    --yes --no-tui --enable-login --replace-display-manager \
    --login-command 'bash -l' >/dev/null

grep -q -- '-S --needed --noconfirm' "$PACMAN_LOG"
grep -q 'greetd' "$PACMAN_LOG"
grep -q '^enable greetd.service$' "$SYSTEMCTL_LOG"
grep -q '^disable sddm.service$' "$SYSTEMCTL_LOG"
grep -q 'tuigreet --time --remember --cmd' "$TMP/etc/greetd/config.toml"
test -f "$TMP/home/.local/state/tty-btw/login.json"
test -f "$TMP/home/.local/state/tty-btw/version"
test -L "$TMP/home/.local/share/tty-btw/current"

python3 - "$TMP/home/.local/state/tty-btw/login.json" <<'PY'
import json
import sys
data = json.load(open(sys.argv[1], encoding="utf-8"))
assert data["manager"] == "greetd", data
assert data["previous_manager"] == "sddm", data
assert data["previous_enabled"] is True, data
PY

echo "installer + packages + greetd: ok"
