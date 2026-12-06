#!/usr/bin/env bash

# Shared paths and install-state detection for the tty-btw installer.

tty_btw_default_prefix() {
    printf '%s\n' "${XDG_DATA_HOME:-$HOME/.local/share}/tty-btw"
}

tty_btw_config_dir() {
    printf '%s\n' "${XDG_CONFIG_HOME:-$HOME/.config}/tty-btw"
}

tty_btw_state_dir() {
    printf '%s\n' "${XDG_STATE_HOME:-$HOME/.local/state}/tty-btw"
}

tty_btw_cache_dir() {
    printf '%s\n' "${XDG_CACHE_HOME:-$HOME/.cache}/tty-btw"
}

tty_btw_bin_dir() {
    printf '%s\n' "${TTY_BTW_BIN_DIR:-$HOME/.local/bin}"
}

detect_install_state() {
    if [ -L "$PREFIX/current" ] && [ -e "$PREFIX/current" ]; then
        printf 'current\n'
        return 0
    fi
    if [ -f "$STATE_DIR/version" ]; then
        printf 'current\n'
        return 0
    fi
    printf 'fresh\n'
}
