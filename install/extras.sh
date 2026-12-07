#!/usr/bin/env bash
# Opt-in AUR extras for tty-btw: Discord, Telegram and the browsh ASCII browser.
#
# The core installer stays official-pacman-only. This script is the explicit
# AUR opt-in. It builds:
#   telegram-tdlib -> telegramtui
#   discordo-git
#   browsh (uses Firefox)
#
# Discord/Telegram here are text-only: no microphone or voice audio.

set -euo pipefail

if [ "$(id -u)" -eq 0 ]; then
    printf 'run extras as your user, not as root\n' >&2
    exit 1
fi

ASSUME_YES=0
DRY_RUN=0
for arg in "$@"; do
    case "$arg" in
        --yes|-y) ASSUME_YES=1 ;;
        --dry-run) DRY_RUN=1 ;;
        *) printf 'unknown option: %s\n' "$arg" >&2; exit 2 ;;
    esac
done

need() {
    command -v "$1" >/dev/null 2>&1 || {
        printf 'missing required command: %s\n' "$1" >&2
        exit 1
    }
}

printf 'tty-btw extras (AUR)\n'
printf '  telegram-tdlib + telegramtui  Telegram TUI (text only)\n'
printf '  discordo-git                 Discord TUI (text only)\n'
printf '  browsh                       ASCII/block web browser (needs Firefox)\n'
printf '\n'

if [ "$DRY_RUN" -eq 1 ]; then
    printf 'dry run: would install base-devel, git, go, firefox, jre21-openjdk, openssl, zlib, cmake, gperf\n'
    printf 'dry run: would build telegram-tdlib, telegramtui, discordo-git, browsh\n'
    exit 0
fi

need pacman
need sudo

SUDO_PASS="${TTY_BTW_SUDO_PASS:-}"
if [ -n "$SUDO_PASS" ]; then
    export -n TTY_BTW_SUDO_PASS
fi
sudo_run() {
    if [ -n "$SUDO_PASS" ]; then
        printf '%s\n' "$SUDO_PASS" | sudo -S "$@"
    else
        sudo "$@"
    fi
}

if [ "$ASSUME_YES" -eq 0 ]; then
    if [ ! -t 0 ]; then
        printf 'no terminal; pass --yes for a non-interactive extras install\n' >&2
        exit 1
    fi
    printf 'Build and install these AUR packages? [y/N] '
    answer=""
    read -r answer || true
    case "$answer" in
        [yY]*) ;;
        *) exit 1 ;;
    esac
fi

if [ -z "$SUDO_PASS" ]; then
    sudo -v
    (
        while true; do
            sudo -n true 2>/dev/null || exit 0
            sleep 50
        done
    ) &
    keepalive=$!
    trap 'kill "$keepalive" 2>/dev/null || true' EXIT
fi

sudo_run pacman -S --needed --noconfirm base-devel git go firefox jre21-openjdk openssl zlib cmake gperf
need git
need makepkg

build_aur() {
    local package="$1"
    local work
    work="$(mktemp -d)"
    printf '\n[ AUR ] %s\n' "$package"
    git clone --depth 1 "https://aur.archlinux.org/${package}.git" "$work/$package"
    (
        cd "$work/$package"
        MAKEFLAGS="-j$(nproc)" makepkg --nodeps --noconfirm
    )
    local -a package_files=()
    mapfile -t package_files < <(find "$work/$package" -maxdepth 1 -name '*.pkg.tar.*' ! -name '*.sig')
    if [ "${#package_files[@]}" -eq 0 ]; then
        printf '[ FAILED ] no package built for %s\n' "$package" >&2
        exit 1
    fi
    sudo_run pacman -U --noconfirm "${package_files[@]}"
    rm -rf "$work"
}

build_aur telegram-tdlib
build_aur telegramtui
build_aur discordo-git
build_aur browsh

printf '\n[ OK ] extras installed\n'
for command_name in telegramtui discordo browsh; do
    if command -v "$command_name" >/dev/null 2>&1; then
        printf '  %s: %s\n' "$command_name" "$(command -v "$command_name")"
    else
        printf '  !! %s is missing after the build\n' "$command_name" >&2
    fi
done
printf '\nDiscord and Telegram are text-only: microphone and voice are not supported in TTY.\n'
printf 'browsh renders sites with terminal blocks; it is not a pixel browser.\n'
