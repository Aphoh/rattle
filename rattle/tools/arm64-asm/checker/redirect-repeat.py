#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Write a negative-test ELF whose first Table::new repeat calls copy."""

import argparse
from pathlib import Path
import runpy


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("elf", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    reader = runpy.run_path(str(Path(__file__).with_name("frame-profile.py")))
    image = bytearray(args.elf.read_bytes())
    call = 0x4219F0
    copy = 0x410D3C
    offset = reader["executable_offset"](image, call, 4)
    word = reader["WORD"]
    if word.unpack_from(image, offset) != (0x97FFBCCC,):
        parser.error("expected the original call to __rt_repeat")
    word.pack_into(image, offset, 0x94000000 | (((copy - call) // 4) & 0x03FFFFFF))
    with args.output.open("xb") as output:
        output.write(image)


if __name__ == "__main__":
    main()
