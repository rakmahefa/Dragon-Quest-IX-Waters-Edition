#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
GAME_FILE="${1:-$SCRIPT_DIR/Water.nds}"

if [[ ! -f "$GAME_FILE" ]]; then
  echo "Water.nds not found: $GAME_FILE" >&2
  echo "Run setup-desmume.sh first, or pass the path to a prepared Water.nds." >&2
  exit 1
fi

emulator="${WATERS_DESMUME_BIN:-}"
if [[ -z "$emulator" ]]; then
  emulator="$(command -v desmume || true)"
fi
if [[ -z "$emulator" || ! -x "$emulator" ]]; then
  echo "DeSmuME executable not found." >&2
  echo "Install DeSmuME 0.9.13 from your Linux distribution and retry." >&2
  echo "You can override the executable with WATERS_DESMUME_BIN=/path/to/desmume." >&2
  exit 1
fi

profile_dir="${WATERS_PROFILE_DIR:-$SCRIPT_DIR/.profile/desmume}"
mkdir -p -- "$profile_dir/home" "$profile_dir/config" "$profile_dir/data" "$profile_dir/cache"

# Keep this game's configuration, save data and cache separate from other games.
export HOME="$profile_dir/home"
export XDG_CONFIG_HOME="$profile_dir/config"
export XDG_DATA_HOME="$profile_dir/data"
export XDG_CACHE_HOME="$profile_dir/cache"

# DEBUG selects DeSmuME's debug-console hardware profile (required by this mod).
# SW selects the software 3D renderer. JIT is intentionally not enabled.
exec "$emulator" --console-type DEBUG --3d-render SW "$GAME_FILE"
