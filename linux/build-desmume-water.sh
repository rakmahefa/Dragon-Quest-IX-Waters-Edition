#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "\${BASH_SOURCE[0]}")" && pwd)"
REPO_URL="https://github.com/TASEmulators/desmume.git"
RELEASE_TAG="release_0_9_13"
PINNED_COMMIT="08b6fade0bc95749acc9820cb9688aaf39d00c87"

usage() {
  cat <<'USAGE'
Usage:
  build-desmume-water.sh --output DIR

Builds a dedicated native DeSmuME 0.9.13 GTK2 binary with the Water debug-console
memory map enabled. This is required because the upstream Linux GTK2 frontend
does not expose the Windows-only --console-type option.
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
for command_name in git autoreconf make pkg-config sdl2-config; do
  command -v "$command_name" >/dev/null 2>&1 || {
    echo "Required build command not found: $command_name" >&2
    exit 1
  }
done

if ! pkg-config --exists gtk+-2.0 glib-2.0 gthread-2.0; then
  echo "GTK2, GLib and GThread development packages are required." >&2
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
grep -Fq 'CommonSettings.DebugConsole = true;' \
  "$source_dir/desmume/src/frontend/posix/gtk2/main.cpp" || {
    echo "Water debug-console activation patch was not applied." >&2
    exit 1
  }

jobs="\${WATERS_BUILD_JOBS:-}"
if [[ -z "$jobs" ]]; then
  jobs="$(getconf _NPROCESSORS_ONLN 2>/dev/null || printf '2')"
fi
[[ "$jobs" =~ ^[1-9][0-9]*$ ]] || {
  echo "WATERS_BUILD_JOBS must be a positive integer." >&2
  exit 2
}

posix_dir="$source_dir/desmume/src/frontend/posix"
echo "Generating DeSmuME GTK2 build files..."
(
  cd "$posix_dir"
  ./autogen.sh
  ./configure --prefix="$stage_dir"
)

echo "Compiling DeSmuME GTK2..."
make -C "$posix_dir" -j "$jobs"
echo "Installing into the temporary staging directory..."
make -C "$posix_dir" install

[[ -x "$stage_dir/bin/desmume" ]] || {
  echo "DeSmuME GTK2 build did not install $stage_dir/bin/desmume." >&2
  exit 1
}
mv -- "$stage_dir/bin/desmume" "$stage_dir/bin/desmume-water"

desktop_file="$stage_dir/share/applications/desmume.desktop"
if [[ -f "$desktop_file" ]]; then
  sed -i 's/^Exec=desmume\([[:space:]]\|$\)/Exec=desmume-water\1/' "$desktop_file"
fi

cat > "$stage_dir/BUILD-DESMUME-INFO.txt" <<INFO
Water's Edition dedicated DeSmuME Linux build
Upstream tag: $RELEASE_TAG
Upstream commit: $PINNED_COMMIT
Frontend: native GTK2
Debug console: enabled in the GTK2 startup path
3D renderer default: internal software rasterizer
JIT default: disabled
Source patch: linux/desmume-water-debug-console.patch
INFO

mv -- "$stage_dir" "$output"
trap - EXIT
rm -rf -- "$tmp_root"

printf 'Built dedicated DeSmuME in: %s\n' "$output"
printf 'Pass this directory to setup-desmume.sh with --emulator-build.\n'
