#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Check that AArch64/Proofs/Add.antt states the words the linked executable holds."""

import argparse
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT.parent / "rattle/tools/arm64-asm/verify"))

from elf import load_elf  # noqa: E402

PROOF = ROOT / "antt/AArch64/Proofs/Add.antt"
HEX = r"0x[0-9a-f]+"
# The call site of the fixture function in `main`.
CALL = 0x4102A0


def proof_fixture(source: str) -> tuple[int, tuple[int, ...]]:
    # Only the literal definitions count: a block comment could hold one the parser ignores.
    if "{-" in source:
        raise ValueError("block comments are unsupported in the fixture proof")
    entries = re.findall(rf"^entry = ({HEX}) # 64[ \t]*$", source, re.MULTILINE)
    lists = re.findall(
        rf"^wordAt k = List\.getD \[\s*({HEX} # 32(?:\s*,\s*{HEX} # 32)*)\s*\] k \(0 # 32\)[ \t]*$",
        source,
        re.MULTILINE,
    )
    if len(entries) != 1 or len(lists) != 1:
        raise ValueError("expected one literal entry and one wordAt definition in Add.antt")
    words = tuple(int(w.replace("# 32", "").strip(), 16) for w in lists[0].split(","))
    return int(entries[0], 16), words


def verify(data: bytes, source: str) -> tuple[int, int]:
    entry, expected = proof_fixture(source)
    image = load_elf(data)
    actual = image.words(entry, 4 * len(expected))
    for index, (got, want) in enumerate(zip(actual, expected, strict=True)):
        if got != want:
            raise ValueError(f"{entry + 4 * index:#x}: ELF holds {got:#010x}, expected {want:#010x}")
    (call,) = image.words(CALL, 4)
    if call >> 26 != 0b100101:
        raise ValueError(f"{CALL:#x}: expected a direct BL")
    immediate = call & ((1 << 26) - 1)
    offset = ((immediate ^ (1 << 25)) - (1 << 25)) * 4
    if CALL + offset != entry:
        raise ValueError(f"{CALL:#x}: BL targets {CALL + offset:#x}, expected {entry:#x}")
    return entry, len(expected)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("elf", type=Path)
    parser.add_argument("--proof", type=Path, default=PROOF)
    args = parser.parse_args()
    try:
        entry, count = verify(args.elf.read_bytes(), args.proof.read_text(encoding="utf-8"))
    except (OSError, ValueError) as error:
        parser.exit(1, f"{error}\n")
    print(f"{count} instruction words match at {entry:#x}, BL confirmed at {CALL:#x}")


if __name__ == "__main__":
    main()
