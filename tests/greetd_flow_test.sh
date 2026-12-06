#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/bin" "$TMP/etc/greetd" "$TMP/state" "$TMP/prefix/current/bin" "$TMP/home"
printf '#!/usr/bin/env bash\nexit 0\n' > "$TMP/bin/greetd"
printf '#!/usr/bin/env bash\nexit 0\n' > "$TMP/bin/tuigreet"
printf '#!/usr/bin/env bash\nexit 0\n' > "$TMP/prefix/current/bin/tty-btw"
chmod +x "$TMP/bin/greetd" "$TMP/bin/tuigreet" "$TMP/prefix/current/bin/tty-btw"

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
chmod +x "$TMP/bin/systemctl" "$TMP/bin/sudo"

printf 'original-config\n' > "$TMP/etc/greetd/config.toml"
export PATH="$TMP/bin:$PATH"
export SYSTEMCTL_LOG="$TMP/systemctl.log"
export PREFIX="$TMP/prefix"
export STATE_DIR="$TMP/state"
export GREETD_CONFIG_DIR="$TMP/etc/greetd"
export TTY_BTW_LOGIN_COMMAND="$TMP/prefix/current/bin/tty-btw"
export REPLACE_DM=1

# shellcheck source=/dev/null
source "$ROOT/install/modules/ui.sh"
# shellcheck source=/dev/null
source "$ROOT/install/modules/login.sh"

login_configure_greetd >/dev/null
grep -q '^enable greetd.service$' "$SYSTEMCTL_LOG"
grep -q '^disable sddm.service$' "$SYSTEMCTL_LOG"
grep -q 'tuigreet --time --remember --cmd' "$TMP/etc/greetd/config.toml"
test -f "$TMP/etc/greetd/config.toml.tty-btw.bak"
python3 - "$TMP/state/login.json" <<'PY'
import json
import sys
data = json.load(open(sys.argv[1], encoding="utf-8"))
assert data["manager"] == "greetd", data
assert data["previous_manager"] == "sddm", data
assert data["previous_enabled"] is True, data
PY

# A second configure must keep the original previous manager.
login_configure_greetd >/dev/null
python3 - "$TMP/state/login.json" <<'PY'
import json
import sys
data = json.load(open(sys.argv[1], encoding="utf-8"))
assert data["previous_manager"] == "sddm", data
assert data["previous_enabled"] is True, data
PY

login_disable_greetd >/dev/null
grep -q '^disable greetd.service$' "$SYSTEMCTL_LOG"
grep -q '^enable sddm.service$' "$SYSTEMCTL_LOG"
grep -q '^original-config$' "$TMP/etc/greetd/config.toml"
test ! -e "$TMP/state/login.json"

echo "greetd flow: ok"
