#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
GAME_FILE="${1:-$SCRIPT_DIR/Water.nds}"
EMULATOR="$SCRIPT_DIR/bin/desmume-water"

if [[ ! -f "$GAME_FILE" ]]; then
  echo "Water.nds not found: $GAME_FILE" >&2
  echo "Run setup-desmume.sh first, or pass the path to a prepared Water.nds." >&2
  exit 1
fi

if [[ ! -x "$EMULATOR" ]]; then
  echo "Dedicated Water DeSmuME binary not found: $EMULATOR" >&2
  echo "Build it with linux/build-desmume-water.sh, then pass the build directory" >&2
  echo "to linux/setup-desmume.sh using --emulator-build." >&2
  echo "Use the dedicated Water GTK3 build; stock distro builds may not expose the required 8 MiB debug-console map." >&2
  exit 1
fi

profile_dir="${WATERS_PROFILE_DIR:-$SCRIPT_DIR/.profile/desmume}"
mkdir -p -- "$profile_dir/home" "$profile_dir/config" "$profile_dir/data" "$profile_dir/cache"
mkdir -p -- "$profile_dir/config/desmume"

# GTK3 DeSmuME reads config.cfg from XDG_CONFIG_HOME/desmume.
# Keep the software rasterizer and interpreter explicit in this isolated profile.
config_file="$profile_dir/config/desmume/config.cfg"
if [[ ! -f "$config_file" ]]; then
  cat > "$config_file" <<'CONFIG'
[Config]
JIT_Enabled=false
JITBlockSize=100
Core3D=1
CONFIG
fi

# DeSmuME's battery saves and path settings are stored below
# XDG_CONFIG_HOME/desmume; keep them away from the user's normal profile.
export HOME="$profile_dir/home"
export XDG_CONFIG_HOME="$profile_dir/config"
export XDG_DATA_HOME="$profile_dir/data"
export XDG_CACHE_HOME="$profile_dir/cache"

# Debug console is enabled in the dedicated DeSmuME GTK3 build itself.
exec "$EMULATOR" "$GAME_FILE"
