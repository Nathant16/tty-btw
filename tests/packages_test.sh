#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/bin"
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
chmod +x "$TMP/bin/pacman" "$TMP/bin/sudo"
export PATH="$TMP/bin:$PATH"
export PACMAN_LOG="$TMP/pacman.log"
export SOURCE_ROOT="$ROOT"
export PACKAGES_DIR="$ROOT/packages"
export ENABLE_LOGIN=1
export NO_PACKAGES=0

# shellcheck source=/dev/null
source "$ROOT/install/modules/packages.sh"

packages_load
test "${#PACKAGES_SELECTED[@]}" -gt 0
printf '%s\n' "${PACKAGES_SELECTED[@]}" | grep -qx tmux
printf '%s\n' "${PACKAGES_SELECTED[@]}" | grep -qx greetd
printf '%s\n' "${PACKAGES_SELECTED[@]}" | grep -qx greetd-tuigreet

install_packages >/dev/null
grep -q -- '-S --needed --noconfirm' "$PACMAN_LOG"

NO_PACKAGES=1
install_packages | grep -q 'skipping packages'

echo "packages flow: ok"
