#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "\${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/emulator-build/bin"

cat > "$TMP/bin/xdelta3" <<'XDELTA'
#!/usr/bin/env bash
set -Eeuo pipefail
output="\${@: -1}"
printf 'mock patched rom' > "$output"
XDELTA

cat > "$TMP/bin/sha256sum" <<'SHA256'
#!/usr/bin/env bash
set -Eeuo pipefail
file="\${@: -1}"
case "$(basename -- "$file")" in
  clean.nds) digest="f305494b1059b2bea0b253777f660018b4cc5e74c43ac422732de6bbe7a63b1f" ;;
  patch.xdelta) digest="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" ;;
  Water.nds) digest="cb46efdd8df4cc66e914101937a70bed1a8068fec10de6bfd9642895b7d46d66" ;;
  *) echo "Unexpected hash target: $file" >&2; exit 1 ;;
esac
printf '%s  %s\n' "$digest" "$file"
SHA256
cat > "$TMP/emulator-build/bin/desmume-water" <<'FAKE'
#!/usr/bin/env bash
exit 0
FAKE
chmod +x "$TMP/bin/xdelta3" "$TMP/bin/sha256sum" "$TMP/emulator-build/bin/desmume-water"
printf 'DeSmuME source build info\n' > "$TMP/emulator-build/BUILD-DESMUME-INFO.txt"

printf 'fake source rom' > "$TMP/clean.nds"
printf 'fake xdelta patch' > "$TMP/patch.xdelta"
printf 'existing DeSmuME save' > "$TMP/Water.dsv"
PATH="$TMP/bin:$PATH" "$ROOT/setup-desmume.sh" \
  --rom "$TMP/clean.nds" \
  --patch "$TMP/patch.xdelta" \
  --save "$TMP/Water.dsv" \
  --emulator-build "$TMP/emulator-build" \
  --output "$TMP/output"

[[ -s "$TMP/output/Water.nds" ]] || { echo "Prepared ROM missing" >&2; exit 1; }
[[ -x "$TMP/output/launch-desmume.sh" ]] || { echo "Launcher not executable" >&2; exit 1; }
[[ -x "$TMP/output/bin/desmume-water" ]] || { echo "Dedicated DeSmuME binary was not packaged" >&2; exit 1; }
[[ -s "$TMP/output/BUILD-INFO.txt" ]] || { echo "Build metadata missing" >&2; exit 1; }
[[ -s "$TMP/output/BUILD-DESMUME-INFO.txt" ]] || { echo "Emulator build metadata missing" >&2; exit 1; }
[[ -s "$TMP/output/.profile/desmume/config/desmume/Water.dsv" ]] || {
  echo "DeSmuME save was not imported into the isolated XDG profile" >&2
  exit 1
}
cmp -s "$TMP/Water.dsv" "$TMP/output/.profile/desmume/config/desmume/Water.dsv" || {
  echo "Imported DeSmuME save differs from the input" >&2
  exit 1
}
[[ ! -e "$TMP/output/clean.nds" && ! -e "$TMP/output/patch.xdelta" ]] || {
  echo "Private inputs were copied into output" >&2
  exit 1
}

if PATH="$TMP/bin:$PATH" "$ROOT/setup-desmume.sh" \
  --rom "$TMP/clean.nds" --patch "$TMP/patch.xdelta" \
  --emulator-build "$TMP/emulator-build" --output "$TMP/output" >/dev/null 2>&1; then
  echo "Setup must refuse to overwrite an existing output" >&2
  exit 1
fi

if PATH="$TMP/bin:$PATH" "$ROOT/setup-desmume.sh" \
  --rom "$TMP/clean.nds" --patch "$TMP/patch.xdelta" --output "$TMP/missing-emulator" >/dev/null 2>&1; then
  echo "Setup must require the dedicated DeSmuME build" >&2
  exit 1
fi

printf 'DeSmuME setup orchestration test passed (xdelta/hash tools mocked).\n'
