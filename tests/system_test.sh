#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/bin" "$TMP/etc/kmscon"
: > "$TMP/kmsconvt@.service"
printf 'font-name=Old Font\nfont-size=12\n' > "$TMP/etc/kmscon/kmscon.conf"
printf 'original issue\n' > "$TMP/etc/issue"

printf '#!/usr/bin/env bash\nexit 0\n' > "$TMP/bin/kmscon"
cat > "$TMP/bin/systemctl" <<'EOF'
#!/usr/bin/env bash
echo "$*" >> "$SYSTEMCTL_LOG"
if [ "$1" = "is-enabled" ] && [ "$2" = "greetd.service" ]; then
    exit 0
fi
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
chmod +x "$TMP/bin/"*
export PATH="$TMP/bin:$PATH"
export SYSTEMCTL_LOG="$TMP/systemctl.log"
export TTY_BTW_KMS_DIR="$TMP/etc/kmscon"
export TTY_BTW_KMS_SERVICE="$TMP/kmsconvt@.service"
export TTY_BTW_ISSUE="$TMP/etc/issue"
export TTY_BTW_ISSUE_SRC="$ROOT/config/issue"
export TTY_BTW_LOGIN_DIR="$TMP/login-lib"
export TTY_BTW_LOGIN_WRAPPER="$TMP/bin/tty-btw-login-test"
export TTY_BTW_LOGIN_SRC="$ROOT/install/login"
export TTY_BTW_LAYOUT_SERVICE="$TMP/tty-btw-layout.service"
export TTY_BTW_LAYOUT_SRC="$ROOT/install/layout"
export TTY_BTW_KEYBOARD_LAYOUT="us,ru"
export TTY_BTW_KEYBOARD_TOGGLE="alt_shift"
export TTY_BTW_SKIP_SHELL=1
export NO_SYSTEM=0

python3 - "$ROOT/install/login/login.py" "$ROOT/config/issue" <<'PY'
import importlib.util
import sys

login_path, issue_path = sys.argv[1:]
spec = importlib.util.spec_from_file_location("btwlogin", login_path)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
assert len(module.LOGO) == 3
assert len({len(line) for line in module.LOGO}) == 1
issue = open(issue_path, encoding="utf-8").read()
for line in module.LOGO:
    assert line.rstrip() in issue
print("login logo: ok")
PY

# shellcheck source=/dev/null
source "$ROOT/install/modules/system.sh"

system_configure_console >/dev/null
grep -q '^font-name=JetBrainsMono Nerd Font Mono$' "$TTY_BTW_KMS_DIR/kmscon.conf"
grep -q '^font-size=24$' "$TTY_BTW_KMS_DIR/kmscon.conf"
grep -q '^xkb-layout=us,ru$' "$TTY_BTW_KMS_DIR/kmscon.conf"
grep -q '^xkb-options=grp:alt_shift_toggle$' "$TTY_BTW_KMS_DIR/kmscon.conf"
grep -qx 'font-name=Old Font' "$TTY_BTW_KMS_DIR/kmscon.conf.tty-btw.bak"
grep -q '^disable getty@tty1.service$' "$SYSTEMCTL_LOG"
grep -q '^enable kmsconvt@tty1.service$' "$SYSTEMCTL_LOG"
grep -q '^disable greetd.service$' "$SYSTEMCTL_LOG"
grep -qx 'original issue' "$TMP/etc/issue.tty-btw.bak"
grep -q 'terminal-first rice' "$TMP/etc/issue"
grep -qx 'no-issue' "$TTY_BTW_KMS_DIR/kmscon.conf"
grep -qx 'no-blink' "$TTY_BTW_KMS_DIR/kmscon.conf"
grep -q '^login=.*tty-btw-login-test$' "$TTY_BTW_KMS_DIR/kmscon.conf"
grep -qx 'palette-background=20,20,23' "$TTY_BTW_KMS_DIR/kmscon.conf"
test -f "$TTY_BTW_LOGIN_DIR/login.py"
test -x "$TTY_BTW_LOGIN_WRAPPER"
test -f "$TTY_BTW_LOGIN_DIR/layout_notify.py"
test -f "$TTY_BTW_LAYOUT_SERVICE"
grep -q '^enable --now tty-btw-layout.service$' "$SYSTEMCTL_LOG"
grep -q '^try-restart tty-btw-layout.service$' "$SYSTEMCTL_LOG"

TTY_BTW_NO_RESTART=1 system_apply_console | grep -q 'restart skipped'
if grep -q -- '--no-block' "$SYSTEMCTL_LOG"; then
    echo "console apply ran despite --no-restart" >&2
    exit 1
fi
system_apply_console >/dev/null
grep -q -- '--no-block restart kmsconvt@tty1.service' "$SYSTEMCTL_LOG"

NO_SYSTEM=1
system_configure_console | grep -q 'skipping /etc'
system_apply_console | grep -q 'skipping console apply'

echo "kmscon system config: ok"
