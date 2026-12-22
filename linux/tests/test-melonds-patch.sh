#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/src"
cp "$ROOT/tests/fixtures/melonds-nds-reset.cpp" "$TMP/src/NDS.cpp"
(
  cd "$TMP"
  git apply --check "$ROOT/melonds-water-8mib.patch"
  git apply "$ROOT/melonds-water-8mib.patch"
)
grep -Fq 'MainRAMMask = 0x7FFFFF;' "$TMP/src/NDS.cpp" || {
  echo "The Water 8 MiB mask was not applied." >&2
  exit 1
}
if grep -Fq 'MainRAMMask = 0x3FFFFF;' "$TMP/src/NDS.cpp"; then
  echo "The stock 4 MiB DS mask remains in the fixture." >&2
  exit 1
fi
printf 'melonDS source patch test passed.\n'
