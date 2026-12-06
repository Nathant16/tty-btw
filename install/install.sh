#!/usr/bin/env bash

set -euo pipefail

# tty-btw installer
#
#   bash -c "$(curl -fsSL https://github.com/Nathant16/tty-btw/raw/main/install/get.sh)"
#
# The installer is Arch-first. It installs packages from packages/*.txt,
# builds a versioned tree under ~/.local/share/tty-btw, deploys user configs
# and leaves the login manager alone unless --enable-login is passed.

SELF_DIR=""
if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
    SELF_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
fi
INSTALL_DIR="${SELF_DIR:-}"
PROJECT_ROOT="$(dirname "${INSTALL_DIR:-/nonexistent}")"
REPO_SLUG="${TTY_BTW_REPO_SLUG:-Nathant16/tty-btw}"

PREFIX="${TTY_BTW_PREFIX:-${XDG_DATA_HOME:-$HOME/.local/share}/tty-btw}"
CONFIG_DIR="${TTY_BTW_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/tty-btw}"
STATE_DIR="${TTY_BTW_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/tty-btw}"
CACHE_DIR="${TTY_BTW_CACHE_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/tty-btw}"
BIN_DIR="${TTY_BTW_BIN_DIR:-$HOME/.local/bin}"
VERSIONS="$PREFIX/versions"

SOURCE_ROOT=""
TARGET_VERSION=""
TARGET_COMMIT=""
OLD_VERSION=""
OLD_COMMIT=""
SNAPSHOT_ID=""
SNAPSHOT_DIR=""
ROOT=""

ASSUME_YES=0
NO_PACKAGES=0
NO_SYSTEM=0
NO_TUI=0
FORCE_TUI=0
DRY_RUN=0
NONINTERACTIVE=0
ACTION="install"
ARG_COUNT=$#
PROFILE_ARG=""
KEYBOARD_LAYOUT_ARG=""
KEYBOARD_TOGGLE_ARG=""
LOGIN_MANAGER_ARG=""
LOGIN_COMMAND_ARG=""
CONSOLE_FONT_ARG=""
ENABLE_LOGIN=0
DISABLE_LOGIN=0
REPLACE_DM=0

usage() {
    cat <<'USAGE'
tty-btw installer

  (no args)             start the TUI installer when on a terminal
  --yes, -y             do not ask for confirmation
  --no-tui              never start the TUI
  --tui                 force the TUI even with options
  --dry-run             print the plan and change nothing
  --no-packages         do not install packages
  --no-system           do not change /etc (testing)
  --console-font FONT   console font (default: tty-btw-16)
  --profile NAME        vt16 | kmscon | truecolor (default: vt16)
  --keyboard LAYOUT     console layout, e.g. us,ru
  --keyboard-toggle X   alt_shift | ctrl_shift | win_space | caps_lock
  --login MODE          none | greetd (preference only)
  --enable-login        configure and enable greetd at boot (opt-in)
  --disable-login       disable greetd and restore the previous manager
  --replace-display-manager
                        allow --enable-login to disable the current manager
  --login-command CMD   command to start after login (default: tty-btw)
  --prefix PATH         install tree (default: ~/.local/share/tty-btw)
  --update              refresh the managed checkout and reinstall
  --reinstall           reinstall the current source
  --rollback            switch to the previous snapshot
  --uninstall           remove tty-btw, keep a settings backup
  --doctor              check the installed tree and report
  -h, --help            this help

The installer installs packages from packages/*.txt; use --no-packages to skip.
USAGE
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --yes|-y) ASSUME_YES=1; shift ;;
        --no-tui) NO_TUI=1; shift ;;
        --tui) FORCE_TUI=1; shift ;;
        --dry-run) DRY_RUN=1; NO_TUI=1; shift ;;
        --no-packages) NO_PACKAGES=1; shift ;;
        --no-system) NO_SYSTEM=1; shift ;;
        --console-font) CONSOLE_FONT_ARG="${2:?--console-font needs a value}"; shift 2 ;;
        --profile) PROFILE_ARG="${2:?--profile needs a value}"; shift 2 ;;
        --keyboard) KEYBOARD_LAYOUT_ARG="${2:?--keyboard needs a value}"; shift 2 ;;
        --keyboard-toggle) KEYBOARD_TOGGLE_ARG="${2:?--keyboard-toggle needs a value}"; shift 2 ;;
        --login) LOGIN_MANAGER_ARG="${2:?--login needs a value}"; shift 2 ;;
        --enable-login) ENABLE_LOGIN=1; NO_TUI=1; LOGIN_MANAGER_ARG="greetd"; shift ;;
        --disable-login) DISABLE_LOGIN=1; NO_TUI=1; ACTION="disable-login"; shift ;;
        --replace-display-manager) REPLACE_DM=1; shift ;;
        --login-command) LOGIN_COMMAND_ARG="${2:?--login-command needs a value}"; shift 2 ;;
        --prefix) PREFIX="${2:?--prefix needs a value}"; VERSIONS="$PREFIX/versions"; shift 2 ;;
        --update) ACTION="update"; shift ;;
        --reinstall) ACTION="reinstall"; shift ;;
        --rollback) ACTION="rollback"; NO_TUI=1; shift ;;
        --uninstall) ACTION="uninstall"; NO_TUI=1; shift ;;
        --doctor) ACTION="doctor"; NO_TUI=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) printf 'unknown option: %s (try --help)\n' "$1" >&2; exit 2 ;;
    esac
done

export PREFIX CONFIG_DIR STATE_DIR CACHE_DIR BIN_DIR VERSIONS REPO_SLUG
export NO_PACKAGES NO_SYSTEM
export TTY_BTW_CONSOLE_FONT="${CONSOLE_FONT_ARG:-tty-btw-16}"
export TTY_BTW_LOGIN_COMMAND="$LOGIN_COMMAND_ARG"
export TTY_BTW_REPLACE_DM="$REPLACE_DM"

# ---------------------------------------------------------------------------
# source discovery

refresh_source() {
    [ "${TTY_BTW_MANAGED_SOURCE:-0}" = "1" ] || return 0
    command -v git >/dev/null 2>&1 || return 1
    printf 'refreshing the managed checkout\n' >&2
    git -C "$SOURCE_ROOT" fetch --depth 1 origin main && git -C "$SOURCE_ROOT" reset --hard FETCH_HEAD
}

locate_source() {
    if [ -n "$INSTALL_DIR" ] && [ -f "$INSTALL_DIR/modules/deploy.sh" ] && [ -f "$INSTALL_DIR/modules/step_runner.sh" ]; then
        SOURCE_ROOT="$PROJECT_ROOT"
        return 0
    fi

    local managed="$CACHE_DIR/source"
    local cloned=0
    if [ ! -d "$managed/.git" ]; then
        command -v git >/dev/null 2>&1 || {
            printf 'git is required to fetch tty-btw\n' >&2
            exit 1
        }
        printf 'fetching https://github.com/%s\n' "$REPO_SLUG"
        rm -rf "$managed"
        mkdir -p "$(dirname "$managed")"
        git clone --depth 1 "https://github.com/$REPO_SLUG.git" "$managed" >&2 || {
            printf 'could not clone %s\n' "$REPO_SLUG" >&2
            exit 1
        }
        cloned=1
    fi
    SOURCE_ROOT="$managed"
    INSTALL_DIR="$SOURCE_ROOT/install"
    TTY_BTW_MANAGED_SOURCE=1
    if [ "$cloned" -eq 0 ]; then
        refresh_source || {
            printf 'warning: could not refresh %s; using the existing checkout\n' "$managed" >&2
        }
    fi
}

locate_source

PROJECT_ROOT="$SOURCE_ROOT"
INSTALL_DIR="$SOURCE_ROOT/install"
MODULES_DIR="$INSTALL_DIR/modules"
# shellcheck source=/dev/null
source "$MODULES_DIR/os_release.sh"
# shellcheck source=/dev/null
source "$MODULES_DIR/state.sh"
# shellcheck source=/dev/null
source "$MODULES_DIR/version.sh"
# shellcheck source=/dev/null
source "$MODULES_DIR/config.sh"
# shellcheck source=/dev/null
source "$MODULES_DIR/packages.sh"
# shellcheck source=/dev/null
source "$MODULES_DIR/system.sh"
# shellcheck source=/dev/null
source "$MODULES_DIR/deploy.sh"
# shellcheck source=/dev/null
source "$MODULES_DIR/uninstall.sh"
# shellcheck source=/dev/null
source "$MODULES_DIR/ui.sh"
# shellcheck source=/dev/null
source "$MODULES_DIR/login.sh"

for module in os_release.sh state.sh version.sh config.sh packages.sh system.sh deploy.sh uninstall.sh ui.sh login.sh step_runner.sh; do
    if [ ! -f "$MODULES_DIR/$module" ]; then
        printf 'installer source is incomplete: missing %s\n' "$module" >&2
        printf 'remove %s and rerun the installer\n' "$CACHE_DIR/source" >&2
        exit 1
    fi
done

export SOURCE_ROOT PROJECT_ROOT INSTALL_DIR MODULES_DIR

# ---------------------------------------------------------------------------
# environment and preferences

USER_NAME="$(id -un 2>/dev/null || printf '%s' "${USER:-user}")"
OS_NAME="$(os_release_get PRETTY_NAME 2>/dev/null || true)"
[ -n "$OS_NAME" ] || OS_NAME="$(os_release_get NAME 2>/dev/null || true)"
[ -n "$OS_NAME" ] || OS_NAME="Linux"
CPU_INFO="$(awk -F: '/model name/{gsub(/^[ \t]+|[ \t]+$/, "", $2); print $2; exit}' /proc/cpuinfo 2>/dev/null || true)"
[ -n "$CPU_INFO" ] || CPU_INFO="unknown CPU"
GPU_INFO="$(lspci -nn 2>/dev/null | awk -F': ' '/VGA|3D|Display/{print $2; exit}' || true)"
[ -n "$GPU_INFO" ] || GPU_INFO="unknown GPU"

if [ "$ACTION" != "uninstall" ] && [ "$ACTION" != "doctor" ] && [ "$DRY_RUN" -eq 0 ]; then
    mkdir -p "$CONFIG_DIR" "$STATE_DIR" "$CACHE_DIR"
    settings_init
fi

TTY_BTW_PROFILE="${PROFILE_ARG:-$(settings_get profile vt16)}"
TTY_BTW_KEYBOARD_LAYOUT="${KEYBOARD_LAYOUT_ARG:-$(settings_get keyboard.layout us,ru)}"
TTY_BTW_KEYBOARD_TOGGLE="${KEYBOARD_TOGGLE_ARG:-$(settings_get keyboard.toggle alt_shift)}"
TTY_BTW_LOGIN_MANAGER="${LOGIN_MANAGER_ARG:-$(settings_get login.manager none)}"
if [ "$ENABLE_LOGIN" -eq 1 ]; then
    TTY_BTW_LOGIN_MANAGER="greetd"
fi
export TTY_BTW_PROFILE TTY_BTW_KEYBOARD_LAYOUT TTY_BTW_KEYBOARD_TOGGLE TTY_BTW_LOGIN_MANAGER

TARGET_VERSION="$(source_version "$SOURCE_ROOT")"
TARGET_COMMIT="$(source_commit "$SOURCE_ROOT")"
OLD_VERSION="$(get_installed_version)"
OLD_COMMIT="$(get_installed_commit)"
INSTALL_STATE="$(detect_install_state)"
TUI_HANDLED=false

# ---------------------------------------------------------------------------
# actions

if [ "$ACTION" = "uninstall" ]; then
    if [ -f "$STATE_DIR/login.json" ]; then
        die "greetd is configured; run --disable-login before uninstalling"
    fi
    if [ "$ASSUME_YES" -eq 0 ] && [ -t 0 ]; then
        printf 'Remove tty-btw from %s? Settings are backed up. [y/N] ' "$PREFIX"
        answer=""
        read -r answer || true
        case "$answer" in
            [yY]*) ;;
            *) die "cancelled" ;;
        esac
    fi
    uninstall_tty_btw
    exit 0
fi

if [ "$ACTION" = "rollback" ]; then
    current_rel="$(readlink "$PREFIX/current" 2>/dev/null || true)"
    previous_rel="$(readlink "$PREFIX/previous" 2>/dev/null || true)"
    [ -n "$previous_rel" ] || die "no previous snapshot to roll back to"
    [ -d "$PREFIX/$previous_rel" ] || die "previous snapshot is missing: $previous_rel"
    ln -sfn "$previous_rel" "$PREFIX/current"
    ln -sfn "$current_rel" "$PREFIX/previous"
    ROOT="$(readlink -f "$PREFIX/current")"
    SNAPSHOT_ID="$(snapshot_meta_get "$ROOT" id "$(basename "$previous_rel")")"
    TARGET_VERSION="$(snapshot_meta_get "$ROOT" version "$(source_version "$ROOT")")"
    TARGET_COMMIT="$(snapshot_meta_get "$ROOT" commit "$(source_commit "$ROOT")")"
    SNAPSHOT_DIR="$ROOT"
    deploy_files "$ROOT"
    write_version_state "$TARGET_VERSION" "$TARGET_COMMIT" "$SNAPSHOT_ID"
    say "Rolled back to $SNAPSHOT_ID"
    exit 0
fi

if [ "$ACTION" = "doctor" ]; then
    doctor_report
    exit 0
fi

if [ "$DISABLE_LOGIN" -eq 1 ]; then
    login_disable_greetd
    exit 0
fi

if [ "$FORCE_TUI" -eq 1 ] && [ "$NO_TUI" -eq 0 ]; then
    run_installer_ui
elif [ "$ARG_COUNT" -eq 0 ] && [ "$NO_TUI" -eq 0 ]; then
    run_installer_ui
else
    NONINTERACTIVE=1
fi

if [ "$TUI_HANDLED" = true ]; then
    exit 0
fi

if [ "$DRY_RUN" -eq 1 ]; then
    print_plan
    packages_plan
    system_plan_console
    if [ "$ENABLE_LOGIN" -eq 1 ]; then
        login_plan
    fi
    exit 0
fi

packages_plan

if ! confirm_install; then
    die "cancelled"
fi

# ---------------------------------------------------------------------------
# scripted install

prepare_dirs
install_packages || die "package installation failed"
system_configure_console || die "system configuration failed"
check_environment || die "environment check failed"
create_snapshot
activate_snapshot
deploy_files "$ROOT"
write_version_state "$TARGET_VERSION" "$TARGET_COMMIT" "$SNAPSHOT_ID"
if [ "$NO_SYSTEM" -eq 0 ] && { [ "$ENABLE_LOGIN" -eq 1 ] || [ -f "$STATE_DIR/login.json" ]; }; then
    login_configure_greetd
fi
draw_completion_screen
