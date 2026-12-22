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
  cp "$FAKE_FIXTURE_DIR/NDS.cpp" "$dest/src/NDS.cpp"
  cp "$FAKE_FIXTURE_DIR/NDS.h" "$dest/src/NDS.h"
  cp "$FAKE_FIXTURE_DIR/ARMJIT_Memory.cpp" "$dest/src/ARMJIT_Memory.cpp"
  exit 0
fi
if [[ "$1" == "-C" ]]; then
  repo="$2"
  shift 2
  if [[ "$1" == "rev-parse" ]]; then
    printf '%s\n' '068ef39083b4983819ee4ee25c748ff4be59f049'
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
  prefix=""
  while (($#)); do
    if [[ "$1" == "--prefix" ]]; then prefix="$2"; shift 2; else shift; fi
  done
  [[ -n "$prefix" ]] || exit 92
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
FAKE_FIXTURE_DIR="$TMP/fixtures" PATH="$TMP/fake-bin:$PATH" \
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
[[ ! -e "$TMP/Waters-Edition-melonDS/Water.nds" ]] || {
  echo "The emulator build must not contain game files." >&2; exit 1;
}

printf 'melonDS build orchestration test passed (Git/CMake mocked).\n'
