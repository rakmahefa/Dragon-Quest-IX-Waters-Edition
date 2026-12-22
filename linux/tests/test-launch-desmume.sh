#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "\${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/package/bin"

cat > "$TMP/package/bin/desmume-water" <<'FAKE'
#!/usr/bin/env bash
set -Eeuo pipefail
printf '%s\n' "$@" > "$WATERS_TEST_ARGS"
printf '%s\n' "$HOME" "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME" > "$WATERS_TEST_ENV"
FAKE
chmod +x "$TMP/package/bin/desmume-water"
install -m 0755 "$ROOT/launch-desmume.sh" "$TMP/package/launch-desmume.sh"
printf 'test-rom' > "$TMP/Water.nds"

WATERS_PROFILE_DIR="$TMP/profile" \
WATERS_TEST_ARGS="$TMP/args" \
WATERS_TEST_ENV="$TMP/env" \
  "$TMP/package/launch-desmume.sh" "$TMP/Water.nds"

mapfile -t args < "$TMP/args"
[[ "\${#args[@]}" == "1" && "\${args[0]}" == "$TMP/Water.nds" ]] || {
  echo "Launcher should pass only the ROM path; it must not use unsupported GTK2 console flags." >&2
  exit 1
}

mapfile -t env_lines < "$TMP/env"
[[ "\${env_lines[0]}" == "$TMP/profile/home" ]] || { echo "HOME is not isolated" >&2; exit 1; }
[[ "\${env_lines[1]}" == "$TMP/profile/config" ]] || { echo "XDG_CONFIG_HOME is not isolated" >&2; exit 1; }
[[ "\${env_lines[2]}" == "$TMP/profile/data" ]] || { echo "XDG_DATA_HOME is not isolated" >&2; exit 1; }
[[ "\${env_lines[3]}" == "$TMP/profile/cache" ]] || { echo "XDG_CACHE_HOME is not isolated" >&2; exit 1; }

grep -Fq 'JIT_Enabled=false' "$TMP/profile/config/desmume/config.cfg" || {
  echo "JIT is not explicitly disabled in the isolated profile." >&2
  exit 1
}
grep -Fq 'Core3D=1' "$TMP/profile/config/desmume/config.cfg" || {
  echo "The software renderer is not explicitly selected." >&2
  exit 1
}

printf 'DeSmuME launcher smoke test passed.\n'
