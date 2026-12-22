#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/package/bin/portable"
cat > "$TMP/package/bin/melonDS-water" <<'FAKE'
#!/usr/bin/env bash
set -Eeuo pipefail
printf '%s\n' "$@" > "$WATERS_TEST_ARGS"
FAKE
chmod +x "$TMP/package/bin/melonDS-water"
printf '[Emu]\nConsoleType = 0\n[3D]\nRenderer = 0\n' > "$TMP/package/bin/portable/melonDS.toml"
printf 'test-rom' > "$TMP/package/Water.nds"

WATERS_TEST_ARGS="$TMP/args" "$ROOT/launch-melonds.sh" -- 2>/dev/null && {
  echo "Launcher should not treat -- as a game." >&2
  exit 1
} || true
WATERS_TEST_ARGS="$TMP/args" "$ROOT/launch-melonds.sh" "$TMP/package/Water.nds"
mapfile -t args < "$TMP/args"
[[ "${#args[@]}" == "1" && "${args[0]}" == "$TMP/package/Water.nds" ]] || {
  echo "melonDS did not receive the Water.nds path." >&2
  exit 1
}
printf 'melonDS launcher smoke test passed.\n'
