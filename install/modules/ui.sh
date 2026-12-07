#!/usr/bin/env bash

RESET=$'\e[0m'
BOLD=$'\e[1m'
C_BLUE=$'\e[34m'
C_CYAN=$'\e[36m'
C_GREEN=$'\e[32m'
C_YELLOW=$'\e[33m'
C_RED=$'\e[31m'

say()  { printf '%s::%s %s\n' "$C_CYAN" "$RESET" "$*"; }
ok()   { printf '%s  ok%s %s\n' "$C_GREEN" "$RESET" "$*"; }
warn() { printf '%s  !!%s %s\n' "$C_YELLOW" "$RESET" "$*"; }
die()  { printf '%s  xx%s %s\n' "$C_RED" "$RESET" "$*" >&2; exit 1; }

cleanup_terminal() {
    printf '\e[?25h' 2>/dev/null || true
    stty echo icanon 2>/dev/null || true
}

confirm_install() {
    if [ "${ASSUME_YES:-0}" = "1" ]; then
        return 0
    fi
    if [ ! -t 0 ]; then
        die "no terminal; pass --yes for a non-interactive install"
    fi
    local answer=""
    printf 'Proceed with the install? [Y/n] '
    read -r answer || true
    case "${answer:-Y}" in
        [nN]*) return 1 ;;
    esac
    return 0
}

run_installer_ui() {
    if [ "${NONINTERACTIVE:-0}" = "1" ] || [ "${NO_TUI:-0}" = "1" ] || [ ! -t 0 ] || [ ! -t 1 ]; then
        TUI_HANDLED=false
        return 0
    fi
    if [ ! -f "$INSTALL_DIR/tui.py" ]; then
        warn "TUI installer is missing; falling back to the scripted installer"
        TUI_HANDLED=false
        return 0
    fi
    if ! command -v python3 >/dev/null 2>&1; then
        warn "python3 is missing; falling back to the scripted installer"
        TUI_HANDLED=false
        return 0
    fi

    local ctx_file res_file
    ctx_file="$(mktemp)"
    res_file="$(mktemp)"

    CTX_FILE="$ctx_file" \
    CTX_PROJECT_ROOT="$SOURCE_ROOT" \
    CTX_MODULES_DIR="$INSTALL_DIR/modules" \
    CTX_PREFIX="$PREFIX" \
    CTX_REPO_SLUG="$REPO_SLUG" \
    CTX_INSTALL_STATE="$INSTALL_STATE" \
    CTX_OLD_VERSION="$OLD_VERSION" \
    CTX_TARGET_VERSION="$TARGET_VERSION" \
    CTX_TARGET_COMMIT="$TARGET_COMMIT" \
    CTX_OLD_COMMIT="$OLD_COMMIT" \
    CTX_USER_NAME="$USER_NAME" \
    CTX_OS_NAME="$OS_NAME" \
    CTX_CPU_INFO="$CPU_INFO" \
    CTX_GPU_INFO="$GPU_INFO" \
    CTX_KEYBOARD_LAYOUT="${TTY_BTW_KEYBOARD_LAYOUT:-us,ru}" \
    CTX_KEYBOARD_TOGGLE="${TTY_BTW_KEYBOARD_TOGGLE:-alt_shift}" \
    CTX_PROFILE="${TTY_BTW_PROFILE:-kmscon}" \
    CTX_NO_PACKAGES="${NO_PACKAGES:-0}" \
    CTX_NO_SYSTEM="${NO_SYSTEM:-0}" \
    I18N_DIR="$INSTALL_DIR/lang" \
    python3 -c '
import json, os
payload = {
    "project_root": os.environ["CTX_PROJECT_ROOT"],
    "modules_dir": os.environ["CTX_MODULES_DIR"],
    "prefix": os.environ["CTX_PREFIX"],
    "repo_slug": os.environ["CTX_REPO_SLUG"],
    "install_state": os.environ["CTX_INSTALL_STATE"],
    "old_version": os.environ["CTX_OLD_VERSION"],
    "target_version": os.environ["CTX_TARGET_VERSION"],
    "target_commit": os.environ["CTX_TARGET_COMMIT"],
    "old_commit": os.environ["CTX_OLD_COMMIT"],
    "user_name": os.environ["CTX_USER_NAME"],
    "os_name": os.environ["CTX_OS_NAME"],
    "cpu_info": os.environ["CTX_CPU_INFO"],
    "gpu_info": os.environ["CTX_GPU_INFO"],
    "keyboard_layout": os.environ["CTX_KEYBOARD_LAYOUT"],
    "keyboard_toggle": os.environ["CTX_KEYBOARD_TOGGLE"],
    "profile": os.environ["CTX_PROFILE"],
    "no_packages": os.environ["CTX_NO_PACKAGES"] == "1",
    "no_system": os.environ["CTX_NO_SYSTEM"] == "1",
}
with open(os.environ["CTX_FILE"], "w", encoding="utf-8") as fh:
    json.dump(payload, fh)
'

    local tui_status=0
    I18N_DIR="$INSTALL_DIR/lang" \
        python3 "$INSTALL_DIR/tui.py" --context "$ctx_file" --result "$res_file" || tui_status=$?

    local action="preview"
    if [ -s "$res_file" ]; then
        action="$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1])).get("action", "exit"))' "$res_file" 2>/dev/null || echo exit)"
    fi
    rm -f "$ctx_file" "$res_file"
    TUI_HANDLED=true
    TUI_ACTION="$action"

    if [ "$tui_status" -ne 0 ]; then
        exit "$tui_status"
    fi
    if [ "$action" = "reboot" ]; then
        printf '\nRebooting...\n'
        if command -v systemctl >/dev/null 2>&1; then
            sudo systemctl reboot
        else
            sudo reboot
        fi
        exit 0
    fi
}

doctor_report() {
    local root
    root="$(installed_root)"
    say "tty-btw doctor"
    if [ -n "$root" ] && [ -d "$root" ]; then
        ok "installed at $root"
    else
        warn "tty-btw is not installed at $PREFIX"
    fi
    if [ -f "$STATE_DIR/version" ]; then
        ok "version state: $STATE_DIR/version"
    else
        warn "version state is missing"
    fi
    if [ -f "$CONFIG_DIR/settings.json" ]; then
        ok "settings: $CONFIG_DIR/settings.json"
    else
        warn "settings are missing (run the installer)"
    fi
    local cmd
    for cmd in tmux fish kmscon; do
        if command -v "$cmd" >/dev/null 2>&1; then
            ok "$cmd is available"
        else
            warn "$cmd is missing (run the installer)"
        fi
    done
    if command -v systemctl >/dev/null 2>&1; then
        if systemctl is-enabled kmsconvt@tty1.service >/dev/null 2>&1; then
            ok "kmsconvt@tty1 is enabled"
        else
            warn "kmsconvt@tty1 is not enabled"
        fi
    fi
    return 0
}

draw_completion_screen() {
    cleanup_terminal
    printf '\n'
    printf '%stty-btw %s (%s) installed successfully.%s\n' "$C_GREEN" "${TARGET_VERSION:-?}" "${TARGET_COMMIT:-?}" "$RESET"
    printf '\n'
    printf '  Prefix:   %s\n' "$PREFIX"
    printf '  Settings: %s\n' "$CONFIG_DIR/settings.json"
    printf '  Profile:  %s\n' "${TTY_BTW_PROFILE:-vt16}"
    if [ "${NO_PACKAGES:-0}" = "1" ]; then
        printf '  Packages: skipped (--no-packages)\n'
    else
        printf '  Packages: installed from packages/base.txt\n'
    fi
    printf '\n'
    printf '  tty-btw is installed.\n'
    if [ "${NO_SYSTEM:-0}" = "1" ]; then
        printf '  kmscon was not configured (--no-system).\n'
    elif [ "${TTY_BTW_NO_RESTART:-0}" = "1" ]; then
        printf '  kmscon is configured; restart skipped (--no-restart).\n'
    else
        printf '  kmscon is configured; restarting the console now.\n'
    fi
    printf '\n'
}
