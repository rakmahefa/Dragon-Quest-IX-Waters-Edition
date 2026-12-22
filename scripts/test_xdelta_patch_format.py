#!/usr/bin/env python3
"""Smoke-test the exact standard VCDIFF flags used by source/build.py.

Only a deterministic synthetic byte buffer is used. No game data is read.
"""
from __future__ import annotations

import hashlib
from pathlib import Path
import shutil
import subprocess
import tempfile


def main() -> int:
    xdelta = shutil.which("xdelta3")
    if not xdelta:
        raise SystemExit("xdelta3 must be installed to run this format test.")

    original = (b"Water-Edition-local-vcdiff-fixture-" * 8192) + bytes(range(256)) * 64
    changed = bytearray(original)
    changed[1200:1230] = b"synthetic-patcher-check-only!!"
    changed[50000:50016] = b"VCDIFF-TEST-0001"
    expected = bytes(changed)

    with tempfile.TemporaryDirectory(prefix="water-vcdiff-test-") as temp:
        folder = Path(temp)
        source = folder / "source.bin"
        target = folder / "target.bin"
        patch = folder / "fixture.xdelta"
        output = folder / "decoded.bin"
        source.write_bytes(original)
        target.write_bytes(expected)

        subprocess.run(
            [xdelta, "-e", "-9", "-D", "-S", "none", "-A", "-s",
             str(source), str(target), str(patch)],
            check=True,
        )
        with patch.open("rb") as stream:
            header = stream.read(5)
        if header != bytes.fromhex("d6 c3 c4 00 00"):
            raise SystemExit("Fixture patch does not have the expected VCDIFF header.")

        subprocess.run(
            [xdelta, "-d", "-D", "-s", str(source), str(patch), str(output)],
            check=True,
        )
        actual = output.read_bytes()
        if actual != expected:
            raise SystemExit("VCDIFF round-trip did not reproduce the synthetic target.")

        print(
            "VCDIFF format smoke test passed: "
            f"source={hashlib.sha256(original).hexdigest()} "
            f"target={hashlib.sha256(actual).hexdigest()} "
            f"patch={hashlib.sha256(patch.read_bytes()).hexdigest()}"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
