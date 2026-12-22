#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "\${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/fake-bin" "$TMP/fixtures"

cat > "$TMP/fixtures/main.cpp" <<'FIXTURE'
int main (int argc, char *argv[])
{
  configured_features my_config;

  my_config.parse(argc, argv);
  init_configured_features( &my_config);

  /* X11 multi-threading support */
  if(!XInitThreads())
FIXTURE

cat > "$TMP/fake-bin/git" <<'FAKEGIT'
#!/usr/bin/env bash
set -Eeuo pipefail
if [[ "$1" == "clone" ]]; then
  dest="\${@: -1}"
  mkdir -p "$dest/desmume/src/frontend/posix/gtk2"
  /usr/bin/git -C "$dest" init -q
  cp "$FAKE_FIXTURE_DIR/main.cpp" "$dest/desmume/src/frontend/posix/gtk2/main.cpp"
  cat > "$dest/desmume/src/frontend/posix/autogen.sh" <<'AUTOGEN'
#!/usr/bin/env bash
exit 0
AUTOGEN
  cat > "$dest/desmume/src/frontend/posix/configure" <<'CONFIGURE'
#!/usr/bin/env bash
set -Eeuo pipefail
for arg in "$@"; do
  case "$arg" in
    --prefix=*) printf '%s\n' "\${arg#--prefix=}" > "$FAKE_PREFIX_FILE" ;;
  esac
done
grep -Fq 'CommonSettings.DebugConsole = true;' gtk2/main.cpp || {
  echo "Configure ran before the Water debug-console patch was applied." >&2
  exit 1
}
CONFIGURE
  chmod +x "$dest/desmume/src/frontend/posix/autogen.sh" "$dest/desmume/src/frontend/posix/configure"
  exit 0
fi
if [[ "$1" == "-C" ]]; then
  repo="$2"
  shift 2
  if [[ "$1" == "rev-parse" ]]; then
    printf '%s\n' '08b6fade0bc95749acc9820cb9688aaf39d00c87'
    exit 0
  fi
  if [[ "$1" == "apply" ]]; then
    exec /usr/bin/git -C "$repo" "$@"
  fi
fi
echo "Unexpected fake git invocation: $*" >&2
exit 90
FAKEGIT

cat > "$TMP/fake-bin/pkg-config" <<'PKG'
#!/usr/bin/env bash
exit 0
PKG
cat > "$TMP/fake-bin/sdl2-config" <<'SDL'
#!/usr/bin/env bash
exit 0
SDL
cat > "$TMP/fake-bin/autoreconf" <<'AUTORECONF'
#!/usr/bin/env bash
exit 0
AUTORECONF
cat > "$TMP/fake-bin/make" <<'MAKE'
#!/usr/bin/env bash
set -Eeuo pipefail
for arg in "$@"; do
  if [[ "$arg" == "install" ]]; then
    prefix="$(cat "$FAKE_PREFIX_FILE")"
    [[ -n "$prefix" ]] || { echo "configure prefix was not passed" >&2; exit 1; }
    mkdir -p "$prefix/bin" "$prefix/share/applications"
    printf '#!/usr/bin/env bash\nexit 0\n' > "$prefix/bin/desmume"
    chmod +x "$prefix/bin/desmume"
    printf '[Desktop Entry]\nExec=desmume\n' > "$prefix/share/applications/desmume.desktop"
    exit 0
  fi
done
exit 0
MAKE
chmod +x "$TMP/fake-bin/"*

FAKE_FIXTURE_DIR="$TMP/fixtures" \
FAKE_PREFIX_FILE="$TMP/prefix" \
PATH="$TMP/fake-bin:$PATH" \
  "$ROOT/build-desmume-water.sh" --output "$TMP/DeSmuME-Water"

[[ -x "$TMP/DeSmuME-Water/bin/desmume-water" ]] || {
  echo "Dedicated DeSmuME executable was not staged." >&2; exit 1;
}
grep -Fq 'Exec=desmume-water' "$TMP/DeSmuME-Water/share/applications/desmume.desktop"
grep -Fq 'Debug console: enabled' "$TMP/DeSmuME-Water/BUILD-DESMUME-INFO.txt"
[[ "$(basename -- "$(cat "$TMP/prefix")")" == "stage" ]] || {
  echo "DeSmuME configure did not receive the staging prefix." >&2; exit 1;
}

printf 'DeSmuME build orchestration test passed (Git/configure/make mocked).\n'
