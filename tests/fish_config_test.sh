#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"

if ! command -v fish >/dev/null 2>&1; then
    echo "fish config: skipped (fish is not installed)"
    exit 0
fi

fish -n "$ROOT/config/fish/conf.d/tty-btw.fish"
echo "fish config: ok"
