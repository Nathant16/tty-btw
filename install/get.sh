#!/usr/bin/env bash
set -e

# Bootstrap entry point for a one-line install:
#   bash -c "$(curl -fsSL https://github.com/Nathant16/tty-btw/raw/main/install/get.sh)"
#
# The repository is cloned to a temporary directory, so the installer never
# runs a stale raw-CDN copy of itself.

main() {
    local slug="${TTY_BTW_REPO_SLUG:-Nathant16/tty-btw}"
    local branch="${TTY_BTW_BRANCH:-main}"
    local dir
    dir="$(mktemp -d)"
    trap 'rm -rf "$dir"' EXIT

    if ! command -v git >/dev/null 2>&1; then
        if command -v pacman >/dev/null 2>&1; then
            printf 'installing git for the bootstrap\n' >&2
            sudo pacman -S --needed --noconfirm git || {
                printf 'could not install git\n' >&2
                exit 1
            }
        else
            printf 'git is required to fetch tty-btw\n' >&2
            exit 1
        fi
    fi

    printf 'fetching https://github.com/%s (%s)\n' "$slug" "$branch" >&2
    git clone --depth 1 --branch "$branch" "https://github.com/${slug}.git" "$dir/tty-btw" >&2 || {
        printf 'could not clone %s\n' "$slug" >&2
        exit 1
    }
    bash "$dir/tty-btw/install/install.sh" "$@"
}

main "$@"
