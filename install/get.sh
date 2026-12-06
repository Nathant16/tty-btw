#!/usr/bin/env bash
set -e

# Bootstrap entry point for a one-line install:
#   bash -c "$(curl -fsSL https://raw.githubusercontent.com/Nathant16/tty-btw/main/install/get.sh)"

main() {
    local slug="${TTY_BTW_REPO_SLUG:-Nathant16/tty-btw}"
    local branch="${TTY_BTW_BRANCH:-main}"
    local dir
    dir="$(mktemp -d)"
    trap 'rm -rf "$dir"' EXIT
    curl -fsSL "https://raw.githubusercontent.com/${slug}/${branch}/install/install.sh" -o "$dir/install.sh"
    if [ -t 0 ]; then
        bash "$dir/install.sh" "$@"
    elif (exec </dev/tty) 2>/dev/null; then
        bash "$dir/install.sh" "$@" </dev/tty
    else
        bash "$dir/install.sh" "$@" </dev/null
    fi
}

main "$@"
