#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

cat > "$TMP/fake-desmume" <<'FAKE'
#!/usr/bin/env bash
set -Eeuo pipefail
printf '%s\n' "$@" > "$WATERS_TEST_ARGS"
printf '%s\n' "$HOME" "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME" > "$WATERS_TEST_ENV"
FAKE
chmod +x "$TMP/fake-desmume"
printf 'test-rom' > "$TMP/Water.nds"

WATERS_DESMUME_BIN="$TMP/fake-desmume" \
WATERS_PROFILE_DIR="$TMP/profile" \
WATERS_TEST_ARGS="$TMP/args" \
WATERS_TEST_ENV="$TMP/env" \
  "$ROOT/launch-desmume.sh" "$TMP/Water.nds"

mapfile -t args < "$TMP/args"
[[ "${args[0]}" == "--console-type" && "${args[1]}" == "DEBUG" ]] || { echo "Debug console flag missing" >&2; exit 1; }
[[ "${args[2]}" == "--3d-render" && "${args[3]}" == "SW" ]] || { echo "Software renderer flag missing" >&2; exit 1; }
[[ "${args[4]}" == "$TMP/Water.nds" ]] || { echo "ROM path not passed to emulator" >&2; exit 1; }

mapfile -t env_lines < "$TMP/env"
[[ "${env_lines[0]}" == "$TMP/profile/home" ]] || { echo "HOME is not isolated" >&2; exit 1; }
[[ "${env_lines[1]}" == "$TMP/profile/config" ]] || { echo "XDG_CONFIG_HOME is not isolated" >&2; exit 1; }
[[ "${env_lines[2]}" == "$TMP/profile/data" ]] || { echo "XDG_DATA_HOME is not isolated" >&2; exit 1; }
[[ "${env_lines[3]}" == "$TMP/profile/cache" ]] || { echo "XDG_CACHE_HOME is not isolated" >&2; exit 1; }

printf 'DeSmuME launcher smoke test passed.\n'
