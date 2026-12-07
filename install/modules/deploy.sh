#!/usr/bin/env bash

# Snapshot, activation and file deployment. This module never installs
# packages and never writes outside the user's XDG directories.

prepare_dirs() {
    mkdir -p "$PREFIX" "$VERSIONS" "$CONFIG_DIR" "$STATE_DIR" "$CACHE_DIR" "$BIN_DIR"
    printf '[ OK ] prepared %s\n' "$PREFIX"
}

check_environment() {
    local failed=0

    if [ "$(id -u)" -eq 0 ]; then
        printf '[ FAILED ] do not run the installer as root\n'
        failed=1
    fi

    local os_id="" os_like=""
    if declare -f os_release_get >/dev/null; then
        os_id="$(os_release_get ID 2>/dev/null || true)"
        os_like="$(os_release_get ID_LIKE 2>/dev/null || true)"
    fi
    case " ${os_id,,} ${os_like,,} " in
        *" arch "*) printf '[ OK ] Arch Linux detected\n' ;;
        *) printf '[ WARN ] %s is not Arch Linux; tty-btw targets Arch\n' "${os_id:-unknown OS}" ;;
    esac

    if command -v python3 >/dev/null 2>&1; then
        printf '[ OK ] python3 %s\n' "$(python3 -c 'import platform; print(platform.python_version())' 2>/dev/null || true)"
    else
        printf '[ FAILED ] python3 is required\n'
        failed=1
    fi

    if command -v tar >/dev/null 2>&1; then
        printf '[ OK ] tar\n'
    else
        printf '[ FAILED ] tar is required\n'
        failed=1
    fi

    local cmd
    for cmd in tmux fish git kmscon; do
        if command -v "$cmd" >/dev/null 2>&1; then
            printf '[ OK ] %s\n' "$cmd"
        else
            printf '[ WARN ] %s is not installed\n' "$cmd"
        fi
    done

    return "$failed"
}

create_snapshot() {
    TARGET_VERSION="$(source_version "$SOURCE_ROOT")"
    TARGET_COMMIT="$(source_commit "$SOURCE_ROOT")"
    local dirty
    dirty="$(source_dirty_suffix "$SOURCE_ROOT")"
    SNAPSHOT_ID="$(snapshot_id_for "$TARGET_VERSION" "$TARGET_COMMIT" "$dirty")"
    SNAPSHOT_DIR="$VERSIONS/$SNAPSHOT_ID"

    if [ -d "$SNAPSHOT_DIR" ]; then
        printf '[ OK ] reusing snapshot %s\n' "$SNAPSHOT_ID"
        ROOT="$SNAPSHOT_DIR"
        return 0
    fi

    mkdir -p "$VERSIONS"
    local tmp="${SNAPSHOT_DIR}.tmp.$$"
    rm -rf "$tmp"
    mkdir -p "$tmp"
    printf '[ INFO ] creating snapshot %s\n' "$SNAPSHOT_ID"
    (
        cd "$SOURCE_ROOT"
        tar \
            --exclude=.git \
            --exclude=__pycache__ \
            --exclude='*.pyc' \
            --exclude=.DS_Store \
            -cf - .
    ) | (
        cd "$tmp"
        tar -xf -
    )

    python3 - "$tmp/.tty-btw.json" "$SNAPSHOT_ID" "$TARGET_VERSION" "$TARGET_COMMIT" "$SOURCE_ROOT" <<'PY'
import json
import sys
import time

path, snapshot, version, commit, source = sys.argv[1:]
with open(path, "w", encoding="utf-8") as fh:
    json.dump({
        "id": snapshot,
        "version": version,
        "commit": commit,
        "source": source,
        "installed_at": int(time.time()),
    }, fh, indent=2, sort_keys=True)
    fh.write("\n")
PY

    mv "$tmp" "$SNAPSHOT_DIR"
    ROOT="$SNAPSHOT_DIR"
    printf '[ OK ] %s\n' "$SNAPSHOT_DIR"
}

activate_snapshot() {
    if [ -z "${SNAPSHOT_ID:-}" ] || [ ! -d "${SNAPSHOT_DIR:-}" ]; then
        printf '[ FAILED ] snapshot is missing\n' >&2
        return 1
    fi

    local old_rel=""
    if [ -L "$PREFIX/current" ]; then
        old_rel="$(readlink "$PREFIX/current" || true)"
    fi
    if [ -n "$old_rel" ] && [ "$old_rel" != "versions/$SNAPSHOT_ID" ]; then
        ln -sfn "$old_rel" "$PREFIX/previous"
    fi
    ln -sfn "versions/$SNAPSHOT_ID" "$PREFIX/current"
    ROOT="$(readlink -f "$PREFIX/current")"
    printf '[ OK ] current -> %s\n' "$SNAPSHOT_ID"
}

prune_bin_links() {
    [ -d "$BIN_DIR" ] || return 0
    local link target
    for link in "$BIN_DIR"/*; do
        [ -L "$link" ] || continue
        target="$(readlink "$link" || true)"
        case "$target" in
            "$PREFIX/current/bin/"*) rm -f "$link" ;;
        esac
    done
}

deploy_files() {
    ROOT="${1:-$ROOT}"
    [ -d "$ROOT" ] || { printf '[ FAILED ] missing install tree %s\n' "$ROOT" >&2; return 1; }

    prune_bin_links
    local file name
    if [ -d "$ROOT/bin" ]; then
        for file in "$ROOT"/bin/*; do
            [ -f "$file" ] || continue
            name="$(basename "$file")"
            chmod +x "$file" 2>/dev/null || true
            ln -sfn "$PREFIX/current/bin/$name" "$BIN_DIR/$name"
            printf '[ OK ] linked %s\n' "$BIN_DIR/$name"
        done
    fi

    settings_init

    if [ -f "$ROOT/config/settings.example.json" ]; then
        if [ ! -f "$CONFIG_DIR/settings.json" ]; then
            cp -a "$ROOT/config/settings.example.json" "$CONFIG_DIR/settings.json"
            printf '[ OK ] settings.json (defaults)\n'
        fi
    fi

    if [ -f "$ROOT/config/tmux/tty-btw.conf" ]; then
        if [ -f "$CONFIG_DIR/tmux.conf" ] && ! cmp -s "$ROOT/config/tmux/tty-btw.conf" "$CONFIG_DIR/tmux.conf"; then
            cp -a "$CONFIG_DIR/tmux.conf" "$CONFIG_DIR/tmux.conf.bak"
        fi
        cp -a "$ROOT/config/tmux/tty-btw.conf" "$CONFIG_DIR/tmux.conf"
        printf '[ OK ] tmux.conf\n'
    fi

    if [ -f "$ROOT/config/apps.example.tsv" ] && [ ! -f "$CONFIG_DIR/apps.tsv" ]; then
        cp -a "$ROOT/config/apps.example.tsv" "$CONFIG_DIR/apps.tsv"
        printf '[ OK ] apps.tsv (defaults)\n'
    fi

    if [ -f "$ROOT/config/fish/conf.d/tty-btw.fish" ]; then
        local fish_dir="${XDG_CONFIG_HOME:-$HOME/.config}/fish/conf.d"
        mkdir -p "$fish_dir"
        if [ -f "$fish_dir/tty-btw.fish" ] && ! cmp -s "$ROOT/config/fish/conf.d/tty-btw.fish" "$fish_dir/tty-btw.fish"; then
            cp -a "$fish_dir/tty-btw.fish" "$fish_dir/tty-btw.fish.bak"
        fi
        cp -a "$ROOT/config/fish/conf.d/tty-btw.fish" "$fish_dir/tty-btw.fish"
        printf '[ OK ] fish conf.d/tty-btw.fish\n'
    fi

    settings_apply_preferences
    reload_tmux
    printf '[ OK ] profile=%s keyboard=%s\n' \
        "${TTY_BTW_PROFILE:-kmscon}" \
        "${TTY_BTW_KEYBOARD_LAYOUT:-us,ru}"
}

reload_tmux() {
    command -v tmux >/dev/null 2>&1 || return 0

    local has_server=0
    if [ -n "${TMUX:-}" ]; then
        has_server=1
    elif tmux list-sessions >/dev/null 2>&1; then
        has_server=1
    fi
    [ "$has_server" -eq 1 ] || return 0

    tmux set-environment -g TTY_BTW_ROOT "$ROOT" 2>/dev/null || true
    tmux set-environment -g TTY_BTW_TMUX_CONF "$CONFIG_DIR/tmux.conf" 2>/dev/null || true
    tmux set-environment -g PATH "$ROOT/bin:$HOME/.local/bin:$PATH" 2>/dev/null || true
    if tmux source-file "$CONFIG_DIR/tmux.conf" 2>/dev/null; then
        printf '[ OK ] reloaded the running tmux session\n'
    fi
}

installed_root() {
    if [ -L "$PREFIX/current" ]; then
        readlink -f "$PREFIX/current"
    fi
}

print_plan() {
    printf 'tty-btw installer plan\n'
    printf '  source:   %s\n' "$SOURCE_ROOT"
    printf '  prefix:   %s\n' "$PREFIX"
    printf '  version:  %s (%s)\n' "$(source_version "$SOURCE_ROOT")" "$(source_commit "$SOURCE_ROOT")"
    printf '  profile:  %s\n' "${TTY_BTW_PROFILE:-kmscon}"
    printf '  keyboard: %s / %s\n' "${TTY_BTW_KEYBOARD_LAYOUT:-us,ru}" "${TTY_BTW_KEYBOARD_TOGGLE:-alt_shift}"
    printf '  payload:  tty-btw payload\n'
}
