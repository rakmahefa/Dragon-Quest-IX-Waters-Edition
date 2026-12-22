#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_URL="https://github.com/TASEmulators/desmume.git"
RELEASE_TAG="release_0_9_13"
PINNED_COMMIT="08b6fade0bc95749acc9820cb9688aaf39d00c87"

usage() {
  cat <<'USAGE'
Usage:
  build-desmume-water.sh --output DIR

Builds a dedicated native DeSmuME 0.9.13 GTK3 binary with the Water debug-console
memory map enabled. The upstream GTK3 frontend does not expose a console-type
setting, so the source is patched before the Meson build.
USAGE
}

output=""
while (($#)); do
  case "$1" in
    --output) (($# >= 2)) || { echo "Missing value for --output" >&2; exit 2; }; output="$2"; shift 2 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done

[[ -n "$output" ]] || { usage >&2; exit 2; }
for command_name in git meson ninja pkg-config; do
  command -v "$command_name" >/dev/null 2>&1 || {
    echo "Required build command not found: $command_name" >&2
    exit 1
  }
done

if ! pkg-config --atleast-version=3.24 gtk+-3.0; then
  echo "GTK 3.24 or newer development files are required (gtk+-3.0)." >&2
  echo "Install the dependencies listed in linux/README.md and retry." >&2
  exit 1
fi

output="$(realpath -m -- "$output")"
[[ ! -e "$output" ]] || { echo "Output already exists; refusing to overwrite: $output" >&2; exit 1; }
output_parent="$(dirname -- "$output")"
mkdir -p -- "$output_parent"
tmp_root="$(mktemp -d "$output_parent/.desmume-water-build.XXXXXX")"
cleanup() { rm -rf -- "$tmp_root"; }
trap cleanup EXIT

source_dir="$tmp_root/source"
stage_dir="$tmp_root/stage"
build_dir="$tmp_root/build"

echo "Fetching DeSmuME $RELEASE_TAG..."
git clone --depth 1 --branch "$RELEASE_TAG" "$REPO_URL" "$source_dir"
actual_commit="$(git -C "$source_dir" rev-parse HEAD)"
if [[ "$actual_commit" != "$PINNED_COMMIT" ]]; then
  echo "Unexpected DeSmuME source revision." >&2
  echo "Expected: $PINNED_COMMIT" >&2
  echo "Actual:   $actual_commit" >&2
  exit 1
fi

patch_file="$SCRIPT_DIR/desmume-water-debug-console.patch"
git -C "$source_dir" apply --check "$patch_file"
git -C "$source_dir" apply "$patch_file"
gtk_main="$source_dir/desmume/src/frontend/posix/gtk/main.cpp"
grep -Fq 'CommonSettings.DebugConsole = true;' "$gtk_main" || {
  echo "Water debug-console activation patch was not applied to the GTK3 frontend." >&2
  exit 1
}

jobs="${WATERS_BUILD_JOBS:-}"
if [[ -z "$jobs" ]]; then
  jobs="$(getconf _NPROCESSORS_ONLN 2>/dev/null || printf '2')"
fi
[[ "$jobs" =~ ^[1-9][0-9]*$ ]] || {
  echo "WATERS_BUILD_JOBS must be a positive integer." >&2
  exit 2
}

posix_dir="$source_dir/desmume/src/frontend/posix"
echo "Configuring DeSmuME GTK3 with Meson..."
meson setup "$build_dir" "$posix_dir" \
  --prefix "$stage_dir" \
  -Dfrontend-gtk=true \
  -Dfrontend-cli=false

echo "Compiling DeSmuME GTK3..."
meson compile -C "$build_dir" -j "$jobs"
echo "Installing into the temporary staging directory..."
meson install -C "$build_dir"

[[ -x "$stage_dir/bin/desmume" ]] || {
  echo "DeSmuME GTK3 build did not install $stage_dir/bin/desmume." >&2
  exit 1
}
mv -- "$stage_dir/bin/desmume" "$stage_dir/bin/desmume-water"

desktop_file="$stage_dir/share/applications/org.desmume.DeSmuME.desktop"
if [[ -f "$desktop_file" ]]; then
  sed -i \
    -e 's/^TryExec=desmume$/TryExec=desmume-water/' \
    -e 's/^Exec=desmume$/Exec=desmume-water/' \
    "$desktop_file"
fi

[[ -f "$source_dir/desmume/COPYING" ]] || {
  echo "Upstream DeSmuME GPL license file is missing." >&2
  exit 1
}
mkdir -p "$stage_dir/licenses"
install -m 0644 "$source_dir/desmume/COPYING" \
  "$stage_dir/licenses/DeSmuME-GPL-2.0-or-later.txt"
install -m 0755 "$SCRIPT_DIR/launch-desmume.sh" "$stage_dir/launch-desmume.sh"
install -m 0755 "$SCRIPT_DIR/setup-desmume.sh" "$stage_dir/setup-desmume.sh"

cat > "$stage_dir/SOURCE-PROVENANCE.txt" <<PROVENANCE
Emulator: DeSmuME Water GTK3
Upstream repository: $REPO_URL
Upstream tag: $RELEASE_TAG
Upstream commit: $PINNED_COMMIT
Water modification: $SCRIPT_DIR/desmume-water-debug-console.patch
Water patch SHA-256: $(sha256sum "$patch_file" | awk '{print $1}')
Build script: linux/build-desmume-water.sh
Launcher: linux/launch-desmume.sh
ROM preparation helper: linux/setup-desmume.sh
License: GPL-2.0-or-later (licenses/DeSmuME-GPL-2.0-or-later.txt)
Corresponding upstream source: https://github.com/TASEmulators/desmume/tree/$PINNED_COMMIT
PROVENANCE

cat > "$stage_dir/README-WATER.txt" <<'README'
Water's Edition — dedicated DeSmuME GTK3 package

This package contains the Water-modified DeSmuME executable and launch/setup
helpers. It does not contain a game ROM, patch, BIOS, firmware or save file.

To launch a game, place your privately prepared Water.nds beside this file and
run ./launch-desmume.sh. The launcher keeps DeSmuME settings and saves in an
isolated profile below .profile/.

To prepare a game from a clean European dump, xdelta patch and this build:
  ./setup-desmume.sh --rom CLEAN.nds --patch WATER.xdelta \
    --emulator-build "$PWD" --output "$HOME/Games/Waters-Edition-DeSmuME"

See SOURCE-PROVENANCE.txt and licenses/ for build provenance and license.
README

cat > "$stage_dir/BUILD-DESMUME-INFO.txt" <<INFO
Water's Edition dedicated DeSmuME Linux build
Upstream tag: $RELEASE_TAG
Upstream commit: $PINNED_COMMIT
Frontend: native GTK3 (Meson)
Minimum GTK version: 3.24
Debug console: enabled in the GTK3 startup path
3D renderer default: internal software rasterizer
JIT default: disabled
Source patch: linux/desmume-water-debug-console.patch
INFO

mv -- "$stage_dir" "$output"
trap - EXIT
rm -rf -- "$tmp_root"

printf 'Built dedicated DeSmuME in: %s\n' "$output"
printf 'Pass this directory to setup-desmume.sh with --emulator-build.\n'
