#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/package/bin"
cat > "$TMP/bin/xdelta3" <<'XDELTA'
#!/usr/bin/env bash
set -Eeuo pipefail
output="${@: -1}"
printf 'mock patched rom' > "$output"
XDELTA
cat > "$TMP/bin/sha256sum" <<'SHA256'
#!/usr/bin/env bash
set -Eeuo pipefail
file="${@: -1}"
case "$(basename -- "$file")" in
  clean.nds) digest="f305494b1059b2bea0b253777f660018b4cc5e74c43ac422732de6bbe7a63b1f" ;;
  patch.xdelta) digest="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" ;;
  Water.nds) digest="cb46efdd8df4cc66e914101937a70bed1a8068fec10de6bfd9642895b7d46d66" ;;
  *) echo "Unexpected hash target: $file" >&2; exit 1 ;;
esac
printf '%s  %s\n' "$digest" "$file"
SHA256
cat > "$TMP/package/bin/melonDS-water" <<'FAKE'
#!/usr/bin/env bash
exit 0
FAKE
chmod +x "$TMP/bin/xdelta3" "$TMP/bin/sha256sum" "$TMP/package/bin/melonDS-water"
cat > "$TMP/package/launch-melonds.sh" <<'LAUNCH'
#!/usr/bin/env bash
exit 0
LAUNCH
chmod +x "$TMP/package/launch-melonds.sh"
printf 'fake clean rom' > "$TMP/clean.nds"
printf 'fake patch' > "$TMP/patch.xdelta"
dd if=/dev/zero of="$TMP/Water.sav" bs=65536 count=1 status=none

PATH="$TMP/bin:$PATH" "$ROOT/setup-melonds-game.sh" \
  --rom "$TMP/clean.nds" --patch "$TMP/patch.xdelta" \
  --save "$TMP/Water.sav" --output "$TMP/package"

[[ -s "$TMP/package/Water.nds" ]] || { echo "Prepared Water.nds missing." >&2; exit 1; }
[[ -s "$TMP/package/Water.sav" && "$(stat -c '%s' "$TMP/package/Water.sav")" == "65536" ]] || {
  echo "Imported raw save missing or has an unexpected size." >&2
  exit 1
}
[[ -s "$TMP/package/BUILD-GAME-INFO.txt" ]] || { echo "Game build metadata missing." >&2; exit 1; }
[[ ! -e "$TMP/package/clean.nds" && ! -e "$TMP/package/patch.xdelta" ]] || {
  echo "Private ROM or patch was copied into the package." >&2
  exit 1
}

if PATH="$TMP/bin:$PATH" "$ROOT/setup-melonds-game.sh" \
  --rom "$TMP/clean.nds" --patch "$TMP/patch.xdelta" --output "$TMP/package" >/dev/null 2>&1; then
  echo "Game setup must refuse to overwrite an existing Water.nds." >&2
  exit 1
fi

mkdir -p "$TMP/package2/bin"
cp "$TMP/package/bin/melonDS-water" "$TMP/package2/bin/melonDS-water"
cp "$TMP/package/launch-melonds.sh" "$TMP/package2/launch-melonds.sh"
printf 'fake clean rom' > "$TMP/clean2.nds"
printf 'tiny save' > "$TMP/short.sav"
if PATH="$TMP/bin:$PATH" "$ROOT/setup-melonds-game.sh" \
  --rom "$TMP/clean2.nds" --patch "$TMP/patch.xdelta" --save "$TMP/short.sav" \
  --output "$TMP/package2" >/dev/null 2>&1; then
  echo "Game setup must reject non-64-KiB save files." >&2
  exit 1
fi

printf 'melonDS game setup orchestration test passed (xdelta/hash tools mocked).\n'
