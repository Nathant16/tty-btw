#!/usr/bin/env bash

# Package installation from packages/*.txt. The lists are the only source of
# truth; the installer never invents package names.

PACKAGES_DIR="${PACKAGES_DIR:-${SOURCE_ROOT:-.}/packages}"

packages_read_file() {
    local file="$1"
    [ -f "$file" ] || return 1
    awk '{ sub(/#.*/, ""); gsub(/^[ \t]+|[ \t]+$/, ""); if ($0 != "") print $0 }' "$file"
}

packages_files() {
    printf '%s\n' "$PACKAGES_DIR/base.txt"
    if [ "${ENABLE_LOGIN:-0}" = "1" ]; then
        printf '%s\n' "$PACKAGES_DIR/greetd.txt"
    fi
}

packages_selected() {
    local file pkg
    local -a all=()
    while IFS= read -r file; do
        if [ ! -f "$file" ]; then
            printf 'missing package list: %s\n' "$file" >&2
            return 1
        fi
        while IFS= read -r pkg; do
            [ -n "$pkg" ] && all+=("$pkg")
        done < <(packages_read_file "$file")
    done < <(packages_files)
    [ "${#all[@]}" -gt 0 ] || return 1
    printf '%s\n' "${all[@]}" | awk '!seen[$0]++'
}

packages_missing() {
    [ "$#" -gt 0 ] || return 0
    pacman -T "$@" 2>/dev/null || true
}

PACKAGES_SELECTED=()

packages_load() {
    local selected pkg
    PACKAGES_SELECTED=()
    if ! selected="$(packages_selected)"; then
        return 1
    fi
    while IFS= read -r pkg; do
        [ -n "$pkg" ] && PACKAGES_SELECTED+=("$pkg")
    done <<< "$selected"
    [ "${#PACKAGES_SELECTED[@]}" -gt 0 ]
}

install_packages() {
    if [ "${NO_PACKAGES:-0}" = "1" ]; then
        printf '[ WARN ] skipping packages (--no-packages)\n'
        return 0
    fi

    if ! command -v pacman >/dev/null 2>&1; then
        printf '[ FAILED ] package installation requires pacman\n'
        printf '           use --no-packages on non-Arch systems\n' >&2
        return 1
    fi

    if ! packages_load; then
        printf '[ FAILED ] could not read package lists from %s\n' "$PACKAGES_DIR" >&2
        return 1
    fi
    local -a packages=("${PACKAGES_SELECTED[@]}")

    local -a missing=()
    mapfile -t missing < <(packages_missing "${packages[@]}")
    if [ "${#missing[@]}" -eq 0 ]; then
        printf '[ OK ] all selected packages are already installed\n'
        return 0
    fi

    printf '[ INFO ] %s missing packages\n' "${#missing[@]}"
    printf '  %s\n' "${missing[@]}"

    if [ "$(id -u)" -ne 0 ]; then
        if ! command -v sudo >/dev/null 2>&1; then
            printf '[ FAILED ] sudo is required to install packages\n' >&2
            return 1
        fi
        if ! sudo -n true 2>/dev/null; then
            if ! sudo -v; then
                printf '[ FAILED ] sudo authentication failed\n' >&2
                return 1
            fi
        fi
    fi

    if [ "$(id -u)" -eq 0 ]; then
        pacman -S --needed --noconfirm "${missing[@]}"
    else
        sudo pacman -S --needed --noconfirm "${missing[@]}"
    fi
    printf '[ OK ] packages installed\n'
}

packages_plan() {
    if [ "${NO_PACKAGES:-0}" = "1" ]; then
        printf '  packages: skipped (--no-packages)\n'
        return 0
    fi
    if ! command -v pacman >/dev/null 2>&1; then
        printf '  packages: unavailable (no pacman; use --no-packages)\n'
        return 0
    fi

    if ! packages_load; then
        printf '  packages: package lists are missing\n'
        return 0
    fi
    local -a missing=()
    mapfile -t missing < <(packages_missing "${PACKAGES_SELECTED[@]}")
    printf '  packages: %s missing of %s\n' "${#missing[@]}" "${#PACKAGES_SELECTED[@]}"
    if [ "${#missing[@]}" -gt 0 ]; then
        printf '    %s\n' "${missing[*]}"
    fi
}

packages_count() {
    if ! packages_load; then
        printf '0\n'
        return 0
    fi
    printf '%s\n' "${#PACKAGES_SELECTED[@]}"
}
