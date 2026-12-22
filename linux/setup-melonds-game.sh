#!/usr/bin/env bash
set -Eeuo pipefail
DEFAULT_ROM_SHA256="f305494b1059b2bea0b253777f660018b4cc5e74c43ac422732de6bbe7a63b1f"
DEFAULT_OUTPUT_SHA256="cb46efdd8df4cc66e914101937a70bed1a8068fec10de6bfd9642895b7d46d66"

usage() {
  cat <<'USAGE'
Usage:
  setup-melonds-game.sh --rom CLEAN.nds --patch WATER.xdelta --output EMULATOR_DIR [options]

Options:
  --save FILE                   Optional raw 64 KiB melonDS save to import as Water.sav
  --expected-output-sha256 HASH Expected patched game SHA-256 (default: Build 129)
  --help                        Show this help

Build EMULATOR_DIR first with build-melonds-water.sh. The clean ROM and xdelta
patch remain in their original locations and are never copied to EMULATOR_DIR.
USAGE
}

rom=""
patch=""
output=""
save=""
expected_output_sha256="$DEFAULT_OUTPUT_SHA256"

while (($#)); do
  case "$1" in
    --rom) (($# >= 2)) || { echo "Missing value for --rom" >&2; exit 2; }; rom="$2"; shift 2 ;;
    --patch) (($# >= 2)) || { echo "Missing value for --patch" >&2; exit 2; }; patch="$2"; shift 2 ;;
    --output) (($# >= 2)) || { echo "Missing value for --output" >&2; exit 2; }; output="$2"; shift 2 ;;
    --save) (($# >= 2)) || { echo "Missing value for --save" >&2; exit 2; }; save="$2"; shift 2 ;;
    --expected-output-sha256) (($# >= 2)) || { echo "Missing value for --expected-output-sha256" >&2; exit 2; }; expected_output_sha256="$2"; shift 2 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done

[[ -n "$rom" && -n "$patch" && -n "$output" ]] || { usage >&2; exit 2; }
[[ -f "$rom" && -r "$rom" ]] || { echo "ROM not found or unreadable: $rom" >&2; exit 1; }
[[ -f "$patch" && -r "$patch" ]] || { echo "Patch not found or unreadable: $patch" >&2; exit 1; }
[[ -d "$output" ]] || { echo "Emulator directory not found; build it first: $output" >&2; exit 1; }
[[ -x "$output/bin/melonDS-water" && -x "$output/launch-melonds.sh" ]] || {
  echo "This is not a prepared Water melonDS build: $output" >&2
  exit 1
}
[[ ! -e "$output/Water.nds" ]] || { echo "Water.nds already exists; refusing to overwrite." >&2; exit 1; }
[[ "$expected_output_sha256" =~ ^[0-9a-fA-F]{64}$ ]] || { echo "Invalid expected SHA-256" >&2; exit 2; }
command -v xdelta3 >/dev/null 2>&1 || { echo "xdelta3 is required." >&2; exit 1; }
command -v sha256sum >/dev/null 2>&1 || { echo "sha256sum is required." >&2; exit 1; }

rom="$(realpath -- "$rom")"
patch="$(realpath -- "$patch")"
output="$(realpath -- "$output")"
if [[ -n "$save" ]]; then
  [[ -f "$save" && -r "$save" ]] || { echo "Save file not found or unreadable: $save" >&2; exit 1; }
  save="$(realpath -- "$save")"
  save_size="$(stat -c '%s' -- "$save")"
  [[ "$save_size" == "65536" ]] || {
    echo "Only raw 64 KiB melonDS .sav files are accepted for import." >&2
    exit 1
  }
  [[ ! -e "$output/Water.sav" ]] || { echo "Water.sav already exists; refusing to overwrite." >&2; exit 1; }
fi

actual_rom_sha256="$(sha256sum -- "$rom" | awk '{print $1}')"
if [[ "$actual_rom_sha256" != "$DEFAULT_ROM_SHA256" ]]; then
  echo "Unexpected clean ROM SHA-256." >&2
  echo "Expected: $DEFAULT_ROM_SHA256" >&2
  echo "Actual:   $actual_rom_sha256" >&2
  exit 1
fi

tmp_dir="$(mktemp -d "$output/.water-game-setup.XXXXXX")"
cleanup() { rm -rf -- "$tmp_dir"; }
trap cleanup EXIT

xdelta3 -d -s "$rom" "$patch" "$tmp_dir/Water.nds"
actual_output_sha256="$(sha256sum -- "$tmp_dir/Water.nds" | awk '{print $1}')"
if [[ "$actual_output_sha256" != "${expected_output_sha256,,}" ]]; then
  echo "Patched game SHA-256 does not match the expected build." >&2
  echo "Expected: ${expected_output_sha256,,}" >&2
  echo "Actual:   $actual_output_sha256" >&2
  exit 1
fi

if [[ -n "$save" ]]; then
  install -m 0644 "$save" "$tmp_dir/Water.sav"
fi
cat > "$tmp_dir/BUILD-GAME-INFO.txt" <<INFO
Water's Edition melonDS game setup
Patched game SHA-256: $actual_output_sha256
Patch SHA-256: $(sha256sum -- "$patch" | awk '{print $1}')
Original clean ROM SHA-256: $actual_rom_sha256
Imported raw save: $([[ -n "$save" ]] && printf 'yes' || printf 'no')
INFO

install -m 0644 "$tmp_dir/Water.nds" "$output/Water.nds"
if [[ -n "$save" ]]; then
  install -m 0644 "$tmp_dir/Water.sav" "$output/Water.sav"
fi
install -m 0644 "$tmp_dir/BUILD-GAME-INFO.txt" "$output/BUILD-GAME-INFO.txt"

printf 'Prepared Water.nds in: %s\n' "$output"
printf 'Launch with: %q\n' "$output/launch-melonds.sh"
printf 'Keep the game, patch and any save private.\n'
