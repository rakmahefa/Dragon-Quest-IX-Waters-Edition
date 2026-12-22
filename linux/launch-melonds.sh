#!/usr/bin/env bash
set -Eeuo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
GAME_FILE="${1:-$SCRIPT_DIR/Water.nds}"
EMULATOR="$SCRIPT_DIR/bin/melonDS-water"
CONFIG_FILE="$SCRIPT_DIR/bin/portable/melonDS.toml"

if [[ ! -f "$GAME_FILE" ]]; then
  echo "Water.nds not found: $GAME_FILE" >&2
  echo "Run setup-melonds-game.sh after building the dedicated emulator." >&2
  exit 1
fi
if [[ ! -x "$EMULATOR" ]]; then
  echo "Dedicated melonDS binary not found: $EMULATOR" >&2
  echo "Run linux/build-melonds-water.sh first." >&2
  exit 1
fi
if [[ ! -f "$CONFIG_FILE" ]]; then
  echo "Water melonDS configuration not found: $CONFIG_FILE" >&2
  echo "Rebuild the dedicated emulator package." >&2
  exit 1
fi

# The binary is built with ENABLE_JIT=OFF. The portable directory adjacent
# to the executable keeps emulator settings local to this Water installation.
exec "$EMULATOR" "$GAME_FILE"
