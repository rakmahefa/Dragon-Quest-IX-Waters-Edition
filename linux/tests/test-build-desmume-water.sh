#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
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
  dest="${@: -1}"
  mkdir -p "$dest/desmume/src/frontend/posix/gtk"
printf "GNU GENERAL PUBLIC LICENSE Version 2\n" > "$dest/desmume/COPYING"
  /usr/bin/git -C "$dest" init -q
  cp "$FAKE_FIXTURE_DIR/main.cpp" "$dest/desmume/src/frontend/posix/gtk/main.cpp"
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
if [[ "$1" == "--atleast-version=3.24" && "$2" == "gtk+-3.0" ]]; then
  exit 0
fi
exit 1
PKG

cat > "$TMP/fake-bin/meson" <<'MESON'
#!/usr/bin/env bash
set -Eeuo pipefail
case "$1" in
  setup)
    build_dir="$2"
    source_dir="$3"
    shift 3
    prefix=""
    gtk_seen=false
    cli_disabled=false
    while (($#)); do
      case "$1" in
        --prefix) prefix="$2"; shift 2 ;;
        -Dfrontend-gtk=true) gtk_seen=true; shift ;;
        -Dfrontend-cli=false) cli_disabled=true; shift ;;
        *) echo "Unexpected Meson setup option: $1" >&2; exit 91 ;;
      esac
    done
    [[ -n "$prefix" && "$gtk_seen" == true && "$cli_disabled" == true ]] || {
      echo "Meson was not configured for the GTK3-only build." >&2; exit 1;
    }
    grep -Fq 'CommonSettings.DebugConsole = true;' "$source_dir/gtk/main.cpp" || {
      echo "Meson setup ran before the GTK3 Water patch was applied." >&2; exit 1;
    }
    mkdir -p "$build_dir"
    printf '%s\n' "$prefix" > "$FAKE_PREFIX_FILE"
    ;;
  compile)
    [[ "$2" == "-C" && -d "$3" ]] || exit 1
    ;;
  install)
    [[ "$2" == "-C" && -d "$3" ]] || exit 1
    prefix="$(cat "$FAKE_PREFIX_FILE")"
    mkdir -p "$prefix/bin" "$prefix/share/applications"
    printf '#!/usr/bin/env bash\nexit 0\n' > "$prefix/bin/desmume"
    chmod +x "$prefix/bin/desmume"
    printf '[Desktop Entry]\nTryExec=desmume\nExec=desmume\n' > "$prefix/share/applications/org.desmume.DeSmuME.desktop"
    ;;
  *)
    echo "Unexpected fake meson invocation: $*" >&2
    exit 92
    ;;
esac
MESON

cat > "$TMP/fake-bin/ninja" <<'NINJA'
#!/usr/bin/env bash
exit 0
NINJA
chmod +x "$TMP/fake-bin/"*

FAKE_FIXTURE_DIR="$TMP/fixtures" \
FAKE_PREFIX_FILE="$TMP/prefix" \
PATH="$TMP/fake-bin:$PATH" \
  "$ROOT/build-desmume-water.sh" --output "$TMP/DeSmuME-Water"

[[ -x "$TMP/DeSmuME-Water/bin/desmume-water" ]] || {
  echo "Dedicated DeSmuME GTK3 executable was not staged." >&2; exit 1;
}
grep -Fq 'TryExec=desmume-water' "$TMP/DeSmuME-Water/share/applications/org.desmume.DeSmuME.desktop"
grep -Fq 'Exec=desmume-water' "$TMP/DeSmuME-Water/share/applications/org.desmume.DeSmuME.desktop"
grep -Fq 'Frontend: native GTK3 (Meson)' "$TMP/DeSmuME-Water/BUILD-DESMUME-INFO.txt"
grep -Fq 'Debug console: enabled' "$TMP/DeSmuME-Water/BUILD-DESMUME-INFO.txt"
[[ -x "$TMP/DeSmuME-Water/launch-desmume.sh" ]]
[[ -x "$TMP/DeSmuME-Water/setup-desmume.sh" ]]
grep -Fq 'DeSmuME-GPL-2.0-or-later.txt' "$TMP/DeSmuME-Water/SOURCE-PROVENANCE.txt"
test -s "$TMP/DeSmuME-Water/licenses/DeSmuME-GPL-2.0-or-later.txt"
[[ "$(basename -- "$(cat "$TMP/prefix")")" == "stage" ]] || {
  echo "Meson did not receive the staging prefix." >&2; exit 1;
}

printf 'DeSmuME GTK3 build orchestration test passed (Git/Meson mocked).\n'
