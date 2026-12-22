#!/usr/bin/env python3
"""Fail when game ROMs, saves or emulator states are tracked by Git."""
from __future__ import annotations

import os
import subprocess
import sys

FORBIDDEN_SUFFIXES = {
    ".nds",
    ".dsv",
    ".sav",
    ".savestate",
    ".state",
    ".dst",
    ".ml0",
    ".ml1",
    ".ml2",
    ".ml3",
    ".ml4",
    ".ml5",
    ".ml6",
    ".ml7",
    ".ml8",
    ".ml9",
}


def tracked_game_data() -> list[str]:
    result = subprocess.run(
        ["git", "ls-files", "-z"],
        check=True,
        stdout=subprocess.PIPE,
    )
    paths = (os.fsdecode(item) for item in result.stdout.split(b"\0") if item)
    return sorted(path for path in paths if os.path.splitext(path)[1].lower() in FORBIDDEN_SUFFIXES)


def main() -> int:
    offenders = tracked_game_data()
    if offenders:
        print("Forbidden game data is tracked by Git:", file=sys.stderr)
        print("\n".join(f"  {path}" for path in offenders), file=sys.stderr)
        return 1
    print("Repository hygiene check passed: no tracked ROMs, saves or emulator states.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
