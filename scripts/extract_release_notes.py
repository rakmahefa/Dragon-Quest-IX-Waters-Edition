#!/usr/bin/env python3
"""Extract the English changelog section matching a release tag."""
from __future__ import annotations

import re
import sys
from pathlib import Path


def extract(tag: str, changelog: str) -> str:
    version = re.escape(tag)
    heading = re.compile(rf"^###\s+{version}(?:\s|$)")
    lines = changelog.splitlines()

    for index, line in enumerate(lines):
        if not heading.match(line):
            continue
        section: list[str] = []
        for candidate in lines[index + 1 :]:
            if candidate.startswith("## ") or candidate.startswith("### "):
                break
            section.append(candidate)
        result = "\n".join(section).strip()
        if result:
            return result
        break
    raise ValueError(f"No English changelog section found for {tag}")


def main() -> int:
    if len(sys.argv) not in (2, 3):
        print("Usage: extract_release_notes.py vX.Y.Z [CHANGELOG.md]", file=sys.stderr)
        return 2
    tag = sys.argv[1]
    if not re.fullmatch(r"v[0-9]+\.[0-9]+\.[0-9]+", tag):
        print(f"Invalid release tag: {tag}", file=sys.stderr)
        return 2
    changelog_path = Path(sys.argv[2]) if len(sys.argv) == 3 else Path("CHANGELOG.md")
    try:
        changelog = changelog_path.read_text(encoding="utf-8")
        print(extract(tag, changelog))
    except (OSError, ValueError) as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
