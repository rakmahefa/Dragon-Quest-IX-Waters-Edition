#!/usr/bin/env python3
"""Smoke-test standard VCDIFF flags using deterministic synthetic bytes.

No game ROM, BIOS, save or user file is read. Use --output-dir to retain the
synthetic fixture for a browser-WebAssembly worker test.
"""
from __future__ import annotations

import argparse
import hashlib
from pathlib import Path
import shutil
import subprocess
import tempfile


def run_fixture(folder: Path, xdelta: str) -> None:
    original = (b"Water-Edition-local-vcdiff-fixture-" * 8192) + bytes(range(256)) * 64
    changed = bytearray(original)
    changed[1200:1230] = b"synthetic-patcher-check-only!!"
    changed[50000:50016] = b"VCDIFF-TEST-0001"
    expected = bytes(changed)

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


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path)
    args = parser.parse_args()

    xdelta = shutil.which("xdelta3")
    if not xdelta:
        raise SystemExit("xdelta3 must be installed to run this format test.")

    if args.output_dir:
        folder = args.output_dir.resolve()
        folder.mkdir(parents=True, exist_ok=True)
        run_fixture(folder, xdelta)
    else:
        with tempfile.TemporaryDirectory(prefix="water-vcdiff-test-") as temp:
            run_fixture(Path(temp), xdelta)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
