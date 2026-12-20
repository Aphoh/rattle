#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Generate only the bytes and size of an ELF as an AnTT File."""

import argparse
import hashlib
from pathlib import Path


BLOCK_BYTES = 128


def render(data: bytes) -> str:
    # Each integer encodes a fixed-size little-endian block. Coalesce equal
    # blocks, including zero runs, and add a zero region beyond the file.
    blocks = []
    previous = None
    for offset in range(0, len(data) + BLOCK_BYTES, BLOCK_BYTES):
        packed = int.from_bytes(data[offset:offset + BLOCK_BYTES], "little")
        if packed != previous:
            blocks.append((offset, packed))
            previous = packed

    def branches(start: int, end: int, indentation: int) -> list[str]:
        indent = " " * indentation
        if end == start + 1:
            return [f"{indent}{blocks[start][1]:#x}"]
        middle = (start + end) // 2
        offset = blocks[middle][0]
        return [f"{indent}cond (ltb offset {offset:#x})",
                f"{indent}  (", *branches(start, middle, indentation + 4), f"{indent}  )",
                f"{indent}  (", *branches(middle, end, indentation + 4), f"{indent}  )"]

    lines = [
        "-- SPDX-License-Identifier: Apache-2.0",
        f"-- Exact file bytes, SHA-256 {hashlib.sha256(data).hexdigest()}",
        "from Prim.Native.Nat use ℕ, ◌%◌, ◌/◌, ◌^◌",
        "from X86.Base.Bits use Bits",
        "from X86.Init use ◌#◌",
        "from X86User.Abi.Elf use File",
        "from native.Bool use ltb",
        "from std.Bool use cond",
        "",
        "unfoldable pub packed_at : ℕ → ℕ",
        "packed_at offset =",
        *branches(0, len(blocks), 2),
        "",
        "unfoldable pub raw_byte : ℕ → Bits 8",
        f"raw_byte offset = (packed_at offset / (256 ^ (offset % {BLOCK_BYTES}))) # 8",
        "",
        "unfoldable pub file : File",
        f"file = record {{ size = {len(data):#x}; byte = raw_byte }}",
        "",
    ]
    return "\n".join(lines)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("elf", type=Path)
    parser.add_argument("--check", type=Path, help="compare with existing generated AnTT source")
    args = parser.parse_args()
    text = render(args.elf.read_bytes())
    if args.check is None:
        print(text, end="")
    elif args.check.read_text(encoding="utf-8") != text:
        parser.exit(1, f"{args.check} differs from the bytes of {args.elf}\n")


if __name__ == "__main__":
    main()
