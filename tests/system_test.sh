#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/bin" "$TMP/etc" "$TMP/fonts"
printf 'KEYMAP=us\nFONT=default\n' > "$TMP/etc/vconsole.conf"
: > "$TMP/fonts/ter-132n.psf.gz"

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
cat > "$TMP/bin/setfont" <<'EOF'
#!/usr/bin/env bash
echo "$*" >> "$SETFONT_LOG"
exit 0
EOF
chmod +x "$TMP/bin/sudo" "$TMP/bin/setfont"
export PATH="$TMP/bin:$PATH"
export SETFONT_LOG="$TMP/setfont.log"
export TTY_BTW_VCONSOLE="$TMP/etc/vconsole.conf"
export TTY_BTW_CONSOLEFONTS_DIR="$TMP/fonts"
export TTY_BTW_CONSOLE_FONT="ter-132n"
export NO_SYSTEM=0

# shellcheck source=/dev/null
source "$ROOT/install/modules/system.sh"

system_configure_console >/dev/null
grep -qx 'FONT=ter-132n' "$TTY_BTW_VCONSOLE"
grep -qx 'KEYMAP=us' "$TTY_BTW_VCONSOLE"
grep -q 'ter-132n' "$SETFONT_LOG"
test -f "$TTY_BTW_VCONSOLE.tty-btw.bak"
grep -qx 'FONT=default' "$TTY_BTW_VCONSOLE.tty-btw.bak"

NO_SYSTEM=1
system_configure_console | grep -q 'skipping /etc'

# Bundled tty-btw-16 font is copied into the consolefonts directory.
CONSOLE_FONT="tty-btw-16"
BUNDLED_FONT="$TMP/bundled.psf.gz"
: > "$BUNDLED_FONT"
rm -f "$TTY_BTW_VCONSOLE.tty-btw.bak"
printf 'KEYMAP=us\n' > "$TTY_BTW_VCONSOLE"
NO_SYSTEM=0
system_configure_console >/dev/null
grep -qx 'FONT=tty-btw-16' "$TTY_BTW_VCONSOLE"
test -f "$TTY_BTW_CONSOLEFONTS_DIR/tty-btw-16.psf.gz"

echo "system config: ok"
