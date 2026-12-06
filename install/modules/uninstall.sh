#!/usr/bin/env bash

uninstall_stop() {
    printf '[ INFO ] no services are installed by tty-btw\n'
}

uninstall_reset() {
    if declare -f prune_bin_links >/dev/null; then
        prune_bin_links
    fi
    printf '[ OK ] command links removed\n'
}

uninstall_remove() {
    local backup=""
    if [ -d "$CONFIG_DIR" ]; then
        backup="${CONFIG_DIR}.backup-$(date +%Y%m%d-%H%M%S)"
        cp -a "$CONFIG_DIR" "$backup"
        printf '[ OK ] settings backed up to %s\n' "$backup"
    fi
    rm -rf "$PREFIX" "$STATE_DIR" "$CACHE_DIR" "$CONFIG_DIR"
    printf '[ OK ] removed %s\n' "$PREFIX"
    if [ -n "$backup" ]; then
        printf '[ INFO ] settings kept in %s\n' "$backup"
    fi
}

uninstall_tty_btw() {
    uninstall_stop
    uninstall_reset
    uninstall_remove
}
