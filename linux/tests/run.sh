#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "\${BASH_SOURCE[0]}")/.." && pwd)"
bash -n \
  "$ROOT/setup-desmume.sh" \
  "$ROOT/launch-desmume.sh" \
  "$ROOT/build-desmume-water.sh" \
  "$ROOT/build-melonds-water.sh" \
  "$ROOT/launch-melonds.sh" \
  "$ROOT/setup-melonds-game.sh" \
  "$ROOT/tests/test-launch-desmume.sh" \
  "$ROOT/tests/test-setup-desmume.sh" \
  "$ROOT/tests/test-desmume-patch.sh" \
  "$ROOT/tests/test-build-desmume-water.sh" \
  "$ROOT/tests/test-melonds-patch.sh" \
  "$ROOT/tests/test-launch-melonds.sh" \
  "$ROOT/tests/test-setup-melonds-game.sh" \
  "$ROOT/tests/test-build-melonds-water.sh"

"$ROOT/tests/test-launch-desmume.sh"
"$ROOT/tests/test-setup-desmume.sh"
"$ROOT/tests/test-desmume-patch.sh"
"$ROOT/tests/test-build-desmume-water.sh"
"$ROOT/tests/test-melonds-patch.sh"
"$ROOT/tests/test-launch-melonds.sh"
"$ROOT/tests/test-setup-melonds-game.sh"
"$ROOT/tests/test-build-melonds-water.sh"
