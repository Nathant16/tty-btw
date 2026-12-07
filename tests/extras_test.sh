#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"

bash -n "$ROOT/install/extras.sh"
"$ROOT/install/extras.sh" --dry-run | grep -q 'telegramtui'
"$ROOT/install/extras.sh" --dry-run | grep -q 'discordo-git'
"$ROOT/install/extras.sh" --dry-run | grep -q 'browsh'
"$ROOT/install/extras.sh" --dry-run | grep -q 'base-devel'

grep -q 'Discord' "$ROOT/bin/btw-launch"
grep -q 'discordo' "$ROOT/bin/btw-launch"
grep -q 'Telegram' "$ROOT/bin/btw-launch"
grep -q 'telegramtui' "$ROOT/bin/btw-launch"
grep -q 'browsh' "$ROOT/bin/btw-launch"
grep -q 'pane_mode' "$ROOT/bin/btw-launch"

echo "extras: ok"
