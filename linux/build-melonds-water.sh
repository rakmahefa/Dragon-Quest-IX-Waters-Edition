#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_URL="https://github.com/melonDS-emu/melonDS.git"
RELEASE_TAG="1.1"
PINNED_COMMIT="b86390e4428bf38ce4c1ce0e9ca446d6d25955e8"

usage() {
  cat <<'USAGE'
Usage:
  build-melonds-water.sh --output DIR

Builds a dedicated melonDS 1.1 Linux binary with 8 MiB of DS main RAM.
The build is pinned to the official 1.1 tag commit and compiles JIT out.
It requires the Linux development dependencies listed in linux/README.md.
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
for command_name in git cmake; do
  command -v "$command_name" >/dev/null 2>&1 || {
    echo "Required command not found: $command_name" >&2
    exit 1
  }
done

output="$(realpath -m -- "$output")"
[[ ! -e "$output" ]] || { echo "Output already exists; refusing to overwrite: $output" >&2; exit 1; }
output_parent="$(dirname -- "$output")"
mkdir -p -- "$output_parent"
tmp_root="$(mktemp -d "$output_parent/.melonds-water-build.XXXXXX")"
cleanup() { rm -rf -- "$tmp_root"; }
trap cleanup EXIT

source_dir="$tmp_root/source"
stage_dir="$tmp_root/stage"

echo "Fetching melonDS $RELEASE_TAG..."
git clone --depth 1 --branch "$RELEASE_TAG" "$REPO_URL" "$source_dir"
actual_commit="$(git -C "$source_dir" rev-parse HEAD)"
if [[ "$actual_commit" != "$PINNED_COMMIT" ]]; then
  echo "Unexpected melonDS source revision." >&2
  echo "Expected: $PINNED_COMMIT" >&2
  echo "Actual:   $actual_commit" >&2
  exit 1
fi

patch_file="$SCRIPT_DIR/melonds-water-8mib.patch"
git -C "$source_dir" apply --check "$patch_file"
git -C "$source_dir" apply "$patch_file"

# Verify assumptions behind the memory extension before compiling.
grep -Fq 'MainRAMMask = 0x7FFFFF;' "$source_dir/src/NDS.cpp" || {
  echo "8 MiB DS RAM patch was not applied." >&2
  exit 1
}
grep -Fq 'MainRAMMaxSize = 0x1000000;' "$source_dir/src/NDS.h" || {
  echo "Upstream main-RAM allocation changed; review the patch before building." >&2
  exit 1
}
grep -Fq 'case 0x02800000:' "$source_dir/src/ARMJIT_Memory.cpp" || {
  echo "Upstream ARM7 memory mapping changed; review the patch before building." >&2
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

echo "Configuring melonDS with ENABLE_JIT=OFF..."
cmake -S "$source_dir" -B "$source_dir/build" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$stage_dir" \
  -DENABLE_JIT=OFF \
  -DMELONDS_EMBED_BUILD_INFO=ON \
  -DMELONDS_GIT_BRANCH=water-linux-8mib \
  "-DMELONDS_GIT_HASH=$PINNED_COMMIT" \
  -DMELONDS_BUILD_PROVIDER=Water-Edition

echo "Compiling melonDS..."
cmake --build "$source_dir/build" --parallel "$jobs"

echo "Staging the dedicated emulator..."
# CMAKE_INSTALL_PREFIX is set at configure time because upstream's Linux
# install destinations include that prefix directly in their absolute paths.
cmake --install "$source_dir/build"
[[ -x "$stage_dir/bin/melonDS" ]] || {
  echo "melonDS install did not produce $stage_dir/bin/melonDS." >&2
  exit 1
}
mv -- "$stage_dir/bin/melonDS" "$stage_dir/bin/melonDS-water"
mkdir -p -- "$stage_dir/bin/portable"

cat > "$stage_dir/bin/portable/melonDS.toml" <<'CONFIG'
[Emu]
ConsoleType = 0

[3D]
Renderer = 0
CONFIG

desktop_file="$stage_dir/share/applications/net.kuribo64.melonDS.desktop"
if [[ -f "$desktop_file" ]]; then
  sed -i 's/^Exec=melonDS\([[:space:]]\|$\)/Exec=melonDS-water\1/' "$desktop_file"
fi

[[ -f "$source_dir/LICENSE" ]] || {
  echo "Upstream melonDS GPL license file is missing." >&2
  exit 1
}
mkdir -p "$stage_dir/licenses"
install -m 0644 "$source_dir/LICENSE" \
  "$stage_dir/licenses/melonDS-GPL-3.0-or-later.txt"
install -m 0755 "$SCRIPT_DIR/launch-melonds.sh" "$stage_dir/launch-melonds.sh"
install -m 0755 "$SCRIPT_DIR/setup-melonds-game.sh" "$stage_dir/setup-melonds-game.sh"

cat > "$stage_dir/SOURCE-PROVENANCE.txt" <<PROVENANCE
Emulator: melonDS Water 8 MiB
Upstream repository: $REPO_URL
Upstream tag: $RELEASE_TAG
Upstream commit: $PINNED_COMMIT
Water modification: $SCRIPT_DIR/melonds-water-8mib.patch
Water patch SHA-256: $(sha256sum "$patch_file" | awk '{print $1}')
Build script: linux/build-melonds-water.sh
Launcher: linux/launch-melonds.sh
ROM preparation helper: linux/setup-melonds-game.sh
License: GPL-3.0-or-later (licenses/melonDS-GPL-3.0-or-later.txt)
Corresponding upstream source: https://github.com/melonDS-emu/melonDS/tree/$PINNED_COMMIT
PROVENANCE

cat > "$stage_dir/README-WATER.txt" <<'README'
Water's Edition — dedicated melonDS 8 MiB package

This package contains the Water-patched melonDS executable and launch/setup
helpers. It does not contain a game ROM, patch, BIOS, firmware or save file.

To prepare Water.nds from your own clean European dump and Water patch:
  ./setup-melonds-game.sh --rom CLEAN.nds --patch WATER.xdelta --output "$PWD"

Then launch:
  ./launch-melonds.sh

The portable configuration selects DS mode and software rendering. JIT is
disabled in the compiled emulator. See SOURCE-PROVENANCE.txt and licenses/.
README

cat > "$stage_dir/BUILD-MELONDS-INFO.txt" <<INFO
Water's Edition dedicated melonDS Linux build
Upstream tag: $RELEASE_TAG
Upstream commit: $PINNED_COMMIT
DS main RAM mask: 0x7FFFFF (8 MiB)
Backing main RAM allocation: 0x1000000 (16 MiB)
JIT: disabled at compile time
DS mode: selected in bin/portable/melonDS.toml
3D renderer: software
Source patch: linux/melonds-water-8mib.patch
INFO

mv -- "$stage_dir" "$output"
trap - EXIT
rm -rf -- "$tmp_root"

printf 'Built dedicated emulator in: %s\n' "$output"
printf 'Next: run setup-melonds-game.sh to prepare Water.nds in this directory.\n'
printf 'The original game and saves were not downloaded or included.\n'
