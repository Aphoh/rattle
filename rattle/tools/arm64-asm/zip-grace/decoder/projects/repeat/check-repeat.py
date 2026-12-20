#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Check the rt_f26 optimized MIR, linked symbol and quoted specification."""
import argparse
import gzip
import hashlib
from pathlib import Path
import re
import sys


ROOT = Path(__file__).resolve().parent
ITEM = "aaf5ce57cc3efa6f"
NAME = "common::output::repeat"
SYMBOL = "rt_f26"
PREFIX = """0 Assign(4, Binary(Add(Strict), Usize, Copy(1), Copy(2)))
0 Assign(5, Binary(Eq, Usize, Copy(3), Constant(Usize, 1)))
0 Cond(Copy(5), .., ..)
0 if true:"""
NEAR = """0 if false:
0 Assign(52, Operand(Copy(1)))
0 Assign(53, Operand(Copy(3)))
0 Block(..)
1 Loop(..)
2 Assign(54, Binary(Lt, Usize, Copy(52), Copy(4)))
2 Cond(Copy(54), .., ..)
2 if true:
2 if false:
3 Exit(1)
2 Assign(55, Binary(Sub(Strict), Usize, Copy(1), Copy(3)))
2 Assign(56, Extract(Copy(0), 0, 0))
2 WithStorage(57, Term(2), ..)
3 WithStorage(58, Term(2), ..)
4 Assign(59, AddressOf(Place { pointer: Copy(56), ty: Int(U8), projections: [Further(Copy(55))] }))
2 Assign(60, Load(Place { pointer: Copy(59), ty: Term(9), projections: [] }))
2 WithStorage(61, Term(2), ..)
3 WithStorage(62, Term(2), ..)
4 Assign(63, AddressOf(Place { pointer: Copy(56), ty: Int(U8), projections: [Further(Copy(52))] }))
2 Store(Place { pointer: Copy(63), ty: Term(9), projections: [] }, Copy(60))
2 Assign(52, Binary(Add(Strict), Usize, Copy(52), Copy(53)))
2 Assign(64, Binary(Le, Usize, Copy(53), Constant(Usize, 16)))
2 Cond(Copy(64), .., ..)
2 if true:
3 Assign(53, Binary(Add(Strict), Usize, Copy(53), Copy(53)))
2 if false:
0 Return(Copy(4))"""
CONTRACT = """fn repeat(window: &mut [u8], end: usize, run: usize, distance: usize) -> usize
    requires room { end + run + 64 ≤ length window.old }
    requires distance { 1 ≤ distance × distance ≤ end × distance < 32 }
    ensures end { result ≡ end + run }
    ensures written { take result window.new ≡ specs.copy_back run distance (take end window.old) }"""


def check(fixture, zlib):
    if hashlib.sha256((fixture / "decompress").read_bytes()).hexdigest() != (
            "3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866"):
        raise ValueError("pinned decompressor ELF changed")
    rows = (fixture / "function-map.tsv").read_text().splitlines()
    row = f"0x420728\t1452\t{SYMBOL}\t{ITEM}\t{NAME}"
    if [line for line in rows if f"\t{SYMBOL}\t" in line] != [row]:
        raise ValueError("linked symbol or range changed")
    with gzip.open(fixture / "decompress.mir.gz", "rt", encoding="utf-8") as stream:
        functions = re.split(r"(?m)^after ", stream.read())
    matches = [body for body in functions if body.startswith(f"{SYMBOL} ")]
    if len(matches) != 1:
        raise ValueError("expected a unique optimized rt_f26")
    section = ("after " + matches[0].rstrip() + "\n").encode()
    if hashlib.sha256(section).hexdigest() != (
            "c037dbb2ea381c47515b2d5c9d9f173fc5ae9e5615cd6b0f169b10eabfe92893"):
        raise ValueError("optimized rt_f26 captured section changed")
    head, body = matches[0].rstrip().split("\n", 1)
    if not (head.startswith(f"{SYMBOL} {ITEM} {NAME} [] Function ")
            and "terms: [Type(Int(U8))," in head
            and "FixedArray(Term(0), 32)] }, parameters: [Term(1), Usize, Usize, Usize], result: Usize, variables: [Usize, Bool," in head
            and head.endswith("entry: Start, body: .. }")):
        raise ValueError("optimized rt_f26 signature or term changed")
    if not body.startswith(PREFIX + "\n") or body[body.index("\n0 if false:") + 1:] != NEAR:
        raise ValueError("optimized rt_f26 branch or return changed")
    output = (zlib / "common/src/output.rt").read_text()
    if output.count(CONTRACT) != 1:
        raise ValueError("output::repeat contract changed")
    source = (zlib / "format/specs/Deflate.antt").read_text()
    quote = (ROOT / "src/Spec.antt").read_text()
    clauses = quote[quote.index("unfoldable pub copy_back"):quote.index("\n\nunfoldable pub bytes")]
    if source.count("\n" + clauses + "\n\n") != 1:
        raise ValueError("copy_back differs from pinned source")
    paste = (zlib / "lemmas/specs/Paste.antt").read_text()
    spec = (ROOT.parent / "near/src/Spec.antt").read_text()
    copies = spec[spec.index("pub copies :"):spec.index("\n\nunfoldable pub tabulate")]
    if paste.count("\n" + copies + "\n") != 1:
        raise ValueError("copies differs from pinned source")
    print(f"{SYMBOL} {NAME} 0x420728..0x420cd4 optimized MIR, contract, copy_back and copies matched")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("fixture", type=Path)
    parser.add_argument("zlib", type=Path)
    args = parser.parse_args()
    try:
        check(args.fixture, args.zlib)
    except (OSError, ValueError) as error:
        sys.exit(f"check-repeat: {error}")
