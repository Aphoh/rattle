#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Cross-check the two AnTT site certificates with linked code and post-rewrite MIR.

This checks the statement and address proposed by the proof. It cannot establish
that control reaches a site or that the two stack slots contain the specified
locals. Those remain hypotheses of the lowering rules.
"""
import argparse
import gzip
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parent
FUNCTIONS = {
    "main": ("rt_f0", "99f2443abf5b7e5b", "decompress::main"),
    "decode": ("rt_f13", "f947dd53088f555a", "decompress::decode"),
}


def one(pattern, data):
    matches = re.findall(pattern, data, re.MULTILINE)
    if len(matches) != 1:
        raise ValueError(f"expected one match for {pattern}, got {len(matches)}")
    return matches[0]


def check(name, image, mir, proof):
    symbol, item, function = FUNCTIONS[name]
    pc = int(one(rf"^{name}_pc = (0x[0-9a-f]+) # 64$", proof), 16)
    body = one(rf"^{name}_block = record \{{([^}}]+)\}}$", proof)
    expected = tuple(int(one(rf"\bw{i} = (0x[0-9a-f]+) # 32;", body), 16) for i in range(4))
    if image.words(pc, 16) != expected:
        raise ValueError(f"{name} linked words at {pc:#x} differ from {expected}")
    dst, x, y = one(rf"^pub {name}_add : Valid {name}_pc {name}_block (\d+) (\d+) (\d+)$", proof)
    statement = f"Assign({dst}, Binary(Add(Strict), Usize, Copy({x}), Copy({y})))"
    block = one(rf"^after {symbol} {item} {re.escape(function)} [^\n]*\n((?:^\d+ [^\n]*\n)*)", mir)
    one(rf"^\d+ {re.escape(statement)}$", block)
    print(f"{symbol} {function} {pc:#x} {statement}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("elf", type=Path)
    parser.add_argument("mir", type=Path, help="optimized MIR dump (.gz or plain text)")
    parser.add_argument("--verify", type=Path, default=ROOT.parents[1] / "verify",
                        help="directory containing the backend's elf.py")
    args = parser.parse_args()
    sys.path.insert(0, str(args.verify))
    from elf import load_elf

    image = load_elf(args.elf.read_bytes(), 65536)
    opener = gzip.open if args.mir.suffix == ".gz" else open
    with opener(args.mir, "rt", encoding="utf-8") as stream:
        mir = stream.read()
    proof = (ROOT / "src" / "Decompress.antt").read_text()
    for name in FUNCTIONS:
        check(name, image, mir, proof)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as error:
        sys.exit(f"check-sites: {error}")
