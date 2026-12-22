#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_ROM_SHA256="f305494b1059b2bea0b253777f660018b4cc5e74c43ac422732de6bbe7a63b1f"
DEFAULT_OUTPUT_SHA256="cb46efdd8df4cc66e914101937a70bed1a8068fec10de6bfd9642895b7d46d66"

usage() {
  cat <<'USAGE'
Usage:
  setup-desmume.sh --rom CLEAN.nds --patch WATER.xdelta --emulator-build DIR [options]

Options:
  --output DIR                  Output directory (default: ./Waters-Edition-Linux)
  --save FILE                   Optional DeSmuME .dsv save to import as Water.dsv
  --emulator-build DIR          Dedicated build created by build-desmume-water.sh
  --expected-output-sha256 HASH Expected patched ROM SHA-256 (default: Build 129)
  --help                        Show this help

The clean input must be the European YDQP revision 0 dump used by the project.
The ROM, patch and source save remain in their original locations.
USAGE
}

rom=""
patch=""
save=""
emulator_build=""
output="./Waters-Edition-Linux"
expected_output_sha256="$DEFAULT_OUTPUT_SHA256"

while (($#)); do
  case "$1" in
    --rom) (($# >= 2)) || { echo "Missing value for --rom" >&2; exit 2; }; rom="$2"; shift 2 ;;
    --patch) (($# >= 2)) || { echo "Missing value for --patch" >&2; exit 2; }; patch="$2"; shift 2 ;;
    --save) (($# >= 2)) || { echo "Missing value for --save" >&2; exit 2; }; save="$2"; shift 2 ;;
    --emulator-build) (($# >= 2)) || { echo "Missing value for --emulator-build" >&2; exit 2; }; emulator_build="$2"; shift 2 ;;
    --output) (($# >= 2)) || { echo "Missing value for --output" >&2; exit 2; }; output="$2"; shift 2 ;;
    --expected-output-sha256) (($# >= 2)) || { echo "Missing value for --expected-output-sha256" >&2; exit 2; }; expected_output_sha256="$2"; shift 2 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done

[[ -n "$rom" && -n "$patch" && -n "$emulator_build" ]] || { usage >&2; exit 2; }
[[ -f "$rom" && -r "$rom" ]] || { echo "ROM not found or unreadable: $rom" >&2; exit 1; }
[[ -f "$patch" && -r "$patch" ]] || { echo "Patch not found or unreadable: $patch" >&2; exit 1; }
[[ -d "$emulator_build" && -x "$emulator_build/bin/desmume-water" ]] || {
  echo "Dedicated DeSmuME build not found: $emulator_build" >&2
  echo "Build it with linux/build-desmume-water.sh first." >&2
  exit 1
}
if [[ -n "$save" ]]; then
  [[ -f "$save" && -r "$save" ]] || { echo "Save file not found or unreadable: $save" >&2; exit 1; }
  save="$(realpath -- "$save")"
fi
[[ "$expected_output_sha256" =~ ^[0-9a-fA-F]{64}$ ]] || { echo "Invalid expected SHA-256" >&2; exit 2; }
command -v xdelta3 >/dev/null 2>&1 || { echo "xdelta3 is required (install it with your distribution package manager)." >&2; exit 1; }
command -v sha256sum >/dev/null 2>&1 || { echo "sha256sum is required." >&2; exit 1; }

rom="$(realpath -- "$rom")"
patch="$(realpath -- "$patch")"
emulator_build="$(realpath -- "$emulator_build")"
output="$(realpath -m -- "$output")"
[[ ! -e "$output" ]] || { echo "Output already exists; refusing to overwrite: $output" >&2; exit 1; }

actual_rom_sha256="$(sha256sum -- "$rom" | awk '{print $1}')"
if [[ "$actual_rom_sha256" != "$DEFAULT_ROM_SHA256" ]]; then
  echo "Unexpected clean ROM SHA-256." >&2
  echo "Expected: $DEFAULT_ROM_SHA256" >&2
  echo "Actual:   $actual_rom_sha256" >&2
  exit 1
fi

output_parent="$(dirname -- "$output")"
mkdir -p -- "$output_parent"
tmp_dir="$(mktemp -d "${output}.tmp.XXXXXX")"
cleanup() { rm -rf -- "$tmp_dir"; }
trap cleanup EXIT

xdelta3 -d -s "$rom" "$patch" "$tmp_dir/Water.nds"
actual_output_sha256="$(sha256sum -- "$tmp_dir/Water.nds" | awk '{print $1}')"
if [[ "$actual_output_sha256" != "${expected_output_sha256,,}" ]]; then
  echo "Patched ROM SHA-256 does not match the expected build." >&2
  echo "Expected: ${expected_output_sha256,,}" >&2
  echo "Actual:   $actual_output_sha256" >&2
  exit 1
fi

mkdir -p -- "$tmp_dir/bin"
install -m 0755 "$emulator_build/bin/desmume-water" "$tmp_dir/bin/desmume-water"
install -m 0755 "$SCRIPT_DIR/launch-desmume.sh" "$tmp_dir/launch-desmume.sh"
if [[ -f "$emulator_build/BUILD-DESMUME-INFO.txt" ]]; then
  install -m 0644 "$emulator_build/BUILD-DESMUME-INFO.txt" "$tmp_dir/BUILD-DESMUME-INFO.txt"
fi
if [[ -f "$emulator_build/SOURCE-PROVENANCE.txt" ]]; then
  install -m 0644 "$emulator_build/SOURCE-PROVENANCE.txt" "$tmp_dir/SOURCE-PROVENANCE.txt"
fi
if [[ -d "$emulator_build/licenses" ]]; then
  mkdir -p "$tmp_dir/licenses"
  cp -a "$emulator_build/licenses/." "$tmp_dir/licenses/"
fi
cat > "$tmp_dir/BUILD-INFO.txt" <<INFO
Water's Edition Linux setup
Patched game SHA-256: $actual_output_sha256
Patch SHA-256: $(sha256sum -- "$patch" | awk '{print $1}')
Original clean ROM SHA-256: $actual_rom_sha256
Emulator: dedicated Water DeSmuME GTK3 source build
Imported save: $([[ -n "$save" ]] && printf 'yes' || printf 'no')
INFO
if [[ -n "$save" ]]; then
  # DeSmuME's Linux battery path defaults to XDG_CONFIG_HOME/desmume.
  install -D -m 0644 "$save" "$tmp_dir/.profile/desmume/config/desmume/Water.dsv"
fi

mv -- "$tmp_dir" "$output"
trap - EXIT
printf 'Prepared Water.nds in: %s\n' "$output"
printf 'Launch with: %q\n' "$output/launch-desmume.sh"
printf 'The original ROM, patch and source save were not copied. Keep the resulting game private.\n'
