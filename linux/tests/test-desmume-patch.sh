#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "\${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/source/desmume/src/frontend/posix/gtk2"
cat > "$TMP/source/desmume/src/frontend/posix/gtk2/main.cpp" <<'FIXTURE'
int main (int argc, char *argv[])
{
  configured_features my_config;

  my_config.parse(argc, argv);
  init_configured_features( &my_config);

  /* X11 multi-threading support */
  if(!XInitThreads())
FIXTURE
git -C "$TMP/source" init -q
(
  cd "$TMP/source"
  git apply --check "$ROOT/desmume-water-debug-console.patch"
  git apply "$ROOT/desmume-water-debug-console.patch"
)
grep -Fq 'CommonSettings.DebugConsole = true;' \
  "$TMP/source/desmume/src/frontend/posix/gtk2/main.cpp" || {
    echo "The GTK2 DeSmuME debug-console patch was not applied." >&2
    exit 1
  }
printf 'DeSmuME debug-console source patch test passed.\n'
