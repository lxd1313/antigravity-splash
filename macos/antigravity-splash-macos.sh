#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BIN_PATH="$SCRIPT_DIR/build/AntigravitySplash.app/Contents/MacOS/AntigravitySplash"

if [[ ! -x "$BIN_PATH" ]]; then
  "$SCRIPT_DIR/build-macos.sh"
fi

exec "$BIN_PATH" "$@"
