#!/usr/bin/env bash

# System configuration for tty-btw: kmscon replaces the kernel VT, fish is the
# login shell, and tty-btw starts automatically inside kmscon.
# Every change is idempotent and backed up. --no-system skips it for tests.

KMS_CONF_DIR="${TTY_BTW_KMS_DIR:-/etc/kmscon}"
KMS_CONF="$KMS_CONF_DIR/kmscon.conf"
KMS_BACKUP="$KMS_CONF.tty-btw.bak"
KMS_FONT="${TTY_BTW_KMS_FONT:-JetBrainsMono Nerd Font Mono}"
KMS_FONT_SIZE="${TTY_BTW_KMS_FONT_SIZE:-16}"
KMS_LAYOUT="${TTY_BTW_KEYBOARD_LAYOUT:-us,ru}"
KMS_TOGGLE="${TTY_BTW_KEYBOARD_TOGGLE:-alt_shift}"
KMS_SERVICE_FILE="${TTY_BTW_KMS_SERVICE:-/usr/lib/systemd/system/kmsconvt@.service}"
ISSUE_FILE="${TTY_BTW_ISSUE:-/etc/issue}"
ISSUE_BACKUP="${ISSUE_FILE}.tty-btw.bak"
ISSUE_SOURCE="${TTY_BTW_ISSUE_SRC:-${SOURCE_ROOT:-.}/config/issue}"

system_sudo() {
    if [ "$(id -u)" -eq 0 ]; then
        "$@"
    else
        sudo "$@"
    fi
}

system_sudo_ready() {
    if [ "$(id -u)" -eq 0 ]; then
        return 0
    fi
    if ! command -v sudo >/dev/null 2>&1; then
        return 1
    fi
    if system_sudo -n true 2>/dev/null; then
        return 0
    fi
    system_sudo -v
}

system_xkb_option() {
    case "$KMS_TOGGLE" in
        alt_shift) printf 'grp:alt_shift_toggle\n' ;;
        ctrl_shift) printf 'grp:ctrl_shift_toggle\n' ;;
        win_space) printf 'grp:win_space_toggle\n' ;;
        caps_lock) printf 'grp:caps_toggle\n' ;;
        *) printf 'grp:alt_shift_toggle\n' ;;
    esac
}

system_write_kmscon_conf() {
    local tmp="$1"
    cat > "$tmp" <<EOF
# Managed by tty-btw. Changes are safe to edit; the installer keeps a backup.
font-engine=freetype
font-name=$KMS_FONT
font-size=$KMS_FONT_SIZE
term=kmscon
xkb-model=pc105
xkb-layout=$KMS_LAYOUT
xkb-options=$(system_xkb_option)
mouse
sb-size=10000
palette=custom
palette-background=12,12,18
palette-foreground=220,220,230
palette-black=24,24,30
palette-dark-grey=90,90,105
palette-light-grey=190,190,205
palette-white=235,235,245
palette-red=255,100,110
palette-light-red=255,130,140
palette-green=150,220,150
palette-light-green=180,240,180
palette-yellow=235,205,130
palette-light-yellow=255,225,150
palette-blue=120,165,255
palette-light-blue=150,190,255
palette-magenta=220,150,255
palette-light-magenta=240,180,255
palette-cyan=110,215,225
palette-light-cyan=140,240,250
EOF
}

system_configure_console() {
    if [ "${NO_SYSTEM:-0}" = "1" ]; then
        printf '[ WARN ] skipping /etc configuration (--no-system)\n'
        return 0
    fi

    if ! command -v kmscon >/dev/null 2>&1; then
        printf '[ FAILED ] kmscon is not installed\n' >&2
        return 1
    fi
    if [ ! -f "$KMS_SERVICE_FILE" ]; then
        printf '[ FAILED ] kmsconvt@.service is missing\n' >&2
        return 1
    fi
    if ! system_sudo_ready; then
        printf '[ FAILED ] sudo is required to configure kmscon\n' >&2
        return 1
    fi

    mkdir -p "$KMS_CONF_DIR" 2>/dev/null || true
    if [ -f "$KMS_CONF" ] && [ ! -f "$KMS_BACKUP" ]; then
        system_sudo cp -a "$KMS_CONF" "$KMS_BACKUP"
        printf '[ OK ] backed up %s\n' "$KMS_BACKUP"
    fi

    local tmp
    tmp="$(mktemp)"
    system_write_kmscon_conf "$tmp"
    system_sudo install -Dm644 "$tmp" "$KMS_CONF"
    rm -f "$tmp"
    printf '[ OK ] wrote %s\n' "$KMS_CONF"

    if [ -f "$ISSUE_SOURCE" ]; then
        if [ -f "$ISSUE_FILE" ] && [ ! -f "$ISSUE_BACKUP" ]; then
            system_sudo cp -a "$ISSUE_FILE" "$ISSUE_BACKUP"
            printf '[ OK ] backed up %s\n' "$ISSUE_BACKUP"
        fi
        if ! cmp -s "$ISSUE_SOURCE" "$ISSUE_FILE"; then
            system_sudo install -Dm644 "$ISSUE_SOURCE" "$ISSUE_FILE"
            printf '[ OK ] wrote %s\n' "$ISSUE_FILE"
        fi
    fi

    # fish is the login shell; kmscon starts it after /bin/login.
    local fish_bin user_name current_shell
    fish_bin="$(command -v fish || true)"
    user_name="${USER_NAME:-$(id -un)}"
    if [ -n "$fish_bin" ] && [ "${TTY_BTW_SKIP_SHELL:-0}" != "1" ]; then
        current_shell="$(getent passwd "$user_name" | cut -d: -f7)"
        if [ "$current_shell" != "$fish_bin" ]; then
            system_sudo usermod -s "$fish_bin" "$user_name"
            printf '[ OK ] login shell for %s -> %s\n' "$user_name" "$fish_bin"
        fi
    fi

    # Leave our old greetd setup behind; kmscon owns the console now.
    if systemctl is-enabled greetd.service >/dev/null 2>&1; then
        system_sudo systemctl disable greetd.service
        printf '[ OK ] disabled greetd.service\n'
    fi

    system_sudo systemctl daemon-reload
    system_sudo systemctl disable getty@tty1.service 2>/dev/null || true
    system_sudo systemctl enable kmsconvt@tty1.service
    printf '[ OK ] kmsconvt@tty1 enabled; kmscon starts on the next boot\n'
}

system_plan_console() {
    if [ "${NO_SYSTEM:-0}" = "1" ]; then
        printf '  /etc:     skipped (--no-system)\n'
        return 0
    fi
    printf '  console:  kmscon  font=%s %spx  layout=%s\n' "$KMS_FONT" "$KMS_FONT_SIZE" "$KMS_LAYOUT"
    printf '            issue:  %s\n' "$ISSUE_FILE"
    if command -v kmscon >/dev/null 2>&1; then
        printf '            kmscon installed\n'
    else
        printf '            kmscon is missing\n'
    fi
    printf '            shell: %s\n' "$(getent passwd "${USER_NAME:-$(id -un)}" | cut -d: -f7 2>/dev/null)"
}
