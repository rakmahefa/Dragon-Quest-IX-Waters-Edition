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
install -m 0755 "$ROOT/launch-melonds.sh" "$TMP/package/launch-melonds.sh"

if WATERS_TEST_ARGS="$TMP/args" "$TMP/package/launch-melonds.sh" "$TMP/package/missing.nds" >/dev/null 2>&1; then
  echo "Launcher should reject a missing ROM path." >&2
  exit 1
fi
WATERS_TEST_ARGS="$TMP/args" "$TMP/package/launch-melonds.sh" "$TMP/package/Water.nds"
mapfile -t args < "$TMP/args"
[[ "${#args[@]}" == "1" && "${args[0]}" == "$TMP/package/Water.nds" ]] || {
  echo "melonDS did not receive the Water.nds path." >&2
  exit 1
}
printf 'melonDS launcher smoke test passed.\n'
