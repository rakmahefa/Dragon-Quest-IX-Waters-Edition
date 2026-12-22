#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
bash -n "$ROOT/setup-desmume.sh" "$ROOT/launch-desmume.sh" \
  "$ROOT/tests/test-launch-desmume.sh" "$ROOT/tests/test-setup-desmume.sh"
"$ROOT/tests/test-launch-desmume.sh"
"$ROOT/tests/test-setup-desmume.sh"
