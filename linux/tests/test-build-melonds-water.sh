#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/fake-bin" "$TMP/fixtures"

cat > "$TMP/fixtures/NDS.cpp" <<'FIXTURE'
void NDS::Reset()
{
    if (ConsoleType == 1)
    {
        ARM9ClockShift = 2;
        MainRAMMask = 0xFFFFFF;
    }
    else
    {
        ARM9ClockShift = 1;
        MainRAMMask = 0x3FFFFF;
    }
}
FIXTURE
cat > "$TMP/fixtures/NDS.h" <<'FIXTURE'
const u32 MainRAMMaxSize = 0x1000000;
FIXTURE
cat > "$TMP/fixtures/ARMJIT_Memory.cpp" <<'FIXTURE'
case 0x02000000:
case 0x02800000:
FIXTURE

cat > "$TMP/fake-bin/git" <<'FAKEGIT'
#!/usr/bin/env bash
set -Eeuo pipefail
if [[ "$1" == "clone" ]]; then
  dest="${@: -1}"
  mkdir -p "$dest/src"
printf "GNU GENERAL PUBLIC LICENSE Version 3\n" > "$dest/LICENSE"
  cp "$FAKE_FIXTURE_DIR/NDS.cpp" "$dest/src/NDS.cpp"
  cp "$FAKE_FIXTURE_DIR/NDS.h" "$dest/src/NDS.h"
  cp "$FAKE_FIXTURE_DIR/ARMJIT_Memory.cpp" "$dest/src/ARMJIT_Memory.cpp"
  exit 0
fi
if [[ "$1" == "-C" ]]; then
  repo="$2"
  shift 2
  if [[ "$1" == "rev-parse" ]]; then
    printf '%s\n' 'b86390e4428bf38ce4c1ce0e9ca446d6d25955e8'
    exit 0
  fi
  if [[ "$1" == "apply" ]]; then
    exec /usr/bin/git -C "$repo" "$@"
  fi
fi
echo "Unexpected fake git invocation: $*" >&2
exit 90
FAKEGIT

cat > "$TMP/fake-bin/cmake" <<'FAKECMAKE'
#!/usr/bin/env bash
set -Eeuo pipefail
if [[ "$1" == "-S" ]]; then
  for arg in "$@"; do
    case "$arg" in
      -DCMAKE_INSTALL_PREFIX=*) printf '%s\n' "${arg#-DCMAKE_INSTALL_PREFIX=}" > "$FAKE_CMAKE_PREFIX_FILE" ;;
    esac
  done
  while (($#)); do
    if [[ "$1" == "-B" ]]; then
      mkdir -p "$2"
      exit 0
    fi
    shift
  done
  exit 91
fi
if [[ "$1" == "--build" ]]; then
  exit 0
fi
if [[ "$1" == "--install" ]]; then
  prefix="$(cat "$FAKE_CMAKE_PREFIX_FILE")"
  [[ -n "$prefix" ]] || { echo "CMAKE_INSTALL_PREFIX was not set at configure time." >&2; exit 92; }
  mkdir -p "$prefix/bin" "$prefix/share/applications"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$prefix/bin/melonDS"
  chmod +x "$prefix/bin/melonDS"
  printf '[Desktop Entry]\nExec=melonDS\n' > "$prefix/share/applications/net.kuribo64.melonDS.desktop"
  exit 0
fi
echo "Unexpected fake cmake invocation: $*" >&2
exit 93
FAKECMAKE

chmod +x "$TMP/fake-bin/git" "$TMP/fake-bin/cmake"
FAKE_FIXTURE_DIR="$TMP/fixtures" \
FAKE_CMAKE_PREFIX_FILE="$TMP/cmake-prefix" \
PATH="$TMP/fake-bin:$PATH" \
  "$ROOT/build-melonds-water.sh" --output "$TMP/Waters-Edition-melonDS"

[[ -x "$TMP/Waters-Edition-melonDS/bin/melonDS-water" ]] || {
  echo "Dedicated melonDS binary was not staged." >&2; exit 1;
}
[[ -x "$TMP/Waters-Edition-melonDS/launch-melonds.sh" ]] || {
  echo "melonDS launcher was not staged." >&2; exit 1;
}
grep -Fq 'ConsoleType = 0' "$TMP/Waters-Edition-melonDS/bin/portable/melonDS.toml"
grep -Fq 'Renderer = 0' "$TMP/Waters-Edition-melonDS/bin/portable/melonDS.toml"
grep -Fq 'Exec=melonDS-water' "$TMP/Waters-Edition-melonDS/share/applications/net.kuribo64.melonDS.desktop"
grep -Fq 'JIT: disabled at compile time' "$TMP/Waters-Edition-melonDS/BUILD-MELONDS-INFO.txt"
[[ -x "$TMP/Waters-Edition-melonDS/setup-melonds-game.sh" ]]
grep -Fq 'melonDS-GPL-3.0-or-later.txt' "$TMP/Waters-Edition-melonDS/SOURCE-PROVENANCE.txt"
test -s "$TMP/Waters-Edition-melonDS/licenses/melonDS-GPL-3.0-or-later.txt"
[[ "$(basename -- "$(cat "$TMP/cmake-prefix")")" == "stage" ]] || {
  echo "The CMake install prefix did not point at the staging directory." >&2; exit 1;
}
[[ ! -e "$TMP/Waters-Edition-melonDS/Water.nds" ]] || {
  echo "The emulator build must not contain game files." >&2; exit 1;
}

printf 'melonDS build orchestration test passed (Git/CMake mocked).\n'
