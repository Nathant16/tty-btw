#!/usr/bin/env bash
set -euo pipefail

# One step per process. The TUI runs this file with the step id as $1 and
# the install preferences in the environment.

MODULES_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
INSTALL_DIR="$(dirname "$MODULES_DIR")"
PROJECT_ROOT="${PROJECT_ROOT:-$(dirname "$INSTALL_DIR")}"
SOURCE_ROOT="${SOURCE_ROOT:-${TTY_BTW_SOURCE_ROOT:-$PROJECT_ROOT}}"

PREFIX="${TTY_BTW_PREFIX:-${XDG_DATA_HOME:-$HOME/.local/share}/tty-btw}"
CONFIG_DIR="${TTY_BTW_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/tty-btw}"
STATE_DIR="${TTY_BTW_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/tty-btw}"
CACHE_DIR="${TTY_BTW_CACHE_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/tty-btw}"
BIN_DIR="${TTY_BTW_BIN_DIR:-$HOME/.local/bin}"
VERSIONS="$PREFIX/versions"
RUN_STATE="$CACHE_DIR/run.env"

export PREFIX CONFIG_DIR STATE_DIR CACHE_DIR BIN_DIR VERSIONS SOURCE_ROOT
export TTY_BTW_PROFILE="${TTY_BTW_PROFILE:-vt16}"
export TTY_BTW_KEYBOARD_LAYOUT="${TTY_BTW_KEYBOARD_LAYOUT:-us,ru}"
export TTY_BTW_KEYBOARD_TOGGLE="${TTY_BTW_KEYBOARD_TOGGLE:-alt_shift}"
export TTY_BTW_LOGIN_MANAGER="${TTY_BTW_LOGIN_MANAGER:-none}"

source "$MODULES_DIR/os_release.sh"
source "$MODULES_DIR/state.sh"
source "$MODULES_DIR/version.sh"
source "$MODULES_DIR/config.sh"
source "$MODULES_DIR/packages.sh"
source "$MODULES_DIR/system.sh"
source "$MODULES_DIR/deploy.sh"
source "$MODULES_DIR/uninstall.sh"
source "$MODULES_DIR/ui.sh"
source "$MODULES_DIR/login.sh"

load_run_state() {
    if [ -f "$RUN_STATE" ]; then
        # shellcheck disable=SC1090
        source "$RUN_STATE"
    fi
}

save_run_state() {
    mkdir -p "$CACHE_DIR"
    cat > "$RUN_STATE" <<EOF
SNAPSHOT_ID="$SNAPSHOT_ID"
SNAPSHOT_DIR="$SNAPSHOT_DIR"
ROOT="$ROOT"
TARGET_VERSION="$TARGET_VERSION"
TARGET_COMMIT="$TARGET_COMMIT"
EOF
}

step="${1:-}"
case "$step" in
    prepare)
        prepare_dirs
        ;;
    packages)
        install_packages
        ;;
    system)
        system_configure_console
        if [ "${NO_SYSTEM:-0}" != "1" ] && [ -f "$STATE_DIR/login.json" ]; then
            login_configure_greetd
        fi
        ;;
    check)
        check_environment
        ;;
    snapshot)
        prepare_dirs >/dev/null
        create_snapshot
        save_run_state
        ;;
    deploy)
        load_run_state
        if [ -z "${SNAPSHOT_ID:-}" ]; then
            printf '[ FAILED ] no snapshot in %s\n' "$RUN_STATE" >&2
            exit 1
        fi
        activate_snapshot
        deploy_files "$ROOT"
        ;;
    finalize)
        load_run_state
        write_version_state \
            "${TARGET_VERSION:-$(source_version "$SOURCE_ROOT")}" \
            "${TARGET_COMMIT:-$(source_commit "$SOURCE_ROOT")}" \
            "${SNAPSHOT_ID:-}"
        printf '[ OK ] saved %s/version\n' "$STATE_DIR"
        ;;
    uninstall_stop)
        uninstall_stop
        ;;
    uninstall_reset)
        uninstall_reset
        ;;
    uninstall_remove)
        uninstall_remove
        ;;
    *)
        printf '[ FAILED ] unknown step: %s\n' "$step" >&2
        exit 2
        ;;
esac
