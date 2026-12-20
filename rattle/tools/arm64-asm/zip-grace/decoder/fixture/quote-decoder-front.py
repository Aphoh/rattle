"""Verify the reached decoder and allocator slices against the pinned MIR."""
import hashlib
import gzip
from pathlib import Path
import re
import sys

src = Path(sys.argv[1])
raw = src.read_bytes()
if src.suffix == ".gz":
    raw = gzip.decompress(raw)
assert hashlib.sha256(raw).hexdigest() == "d0e260b6e949a9845a845ce2e1cb12e0aef5fba4794c9c2be04754e8fb6e432f"
parts = raw.decode().split("\nafter ")
decoder = next(p for p in parts if p.startswith("rt_f13 f947dd53088f555a decompress::decode "))
header, rest = decoder.split("\n", 1)
assert "parameters: [Term(11)], result: Term(4)" in header
assert rest.startswith("""0 Assign(1, Extract(Copy(0), 0, 1))
0 Assign(2, Binary(Mul(Saturating), Usize, Copy(1), Constant(Usize, 1032)))
0 Assign(3, Extract(Copy(0), 0, 1))
0 Assign(4, Binary(Mul(Saturating), Usize, Copy(3), Constant(Usize, 4)))
0 Assign(5, Binary(Add(Saturating), Usize, Copy(4), Constant(Usize, 65536)))
0 Loop(..)
1 WithStorage(6, Term(3), ..)
2 Assign(7, Binary(Min(Strict), Usize, Copy(5), Copy(2)))
2 Assign(8, Binary(Gt, Usize, Copy(7), Constant(Usize, 9223372036854775807)))
2 Cond(Copy(8), .., ..)
2 if true:
3 Call(9, Function(ItemId { hash: 138411852230245910 }, []), [])
3 Unreachable
2 if false:
2 Call(10, Function(ItemId { hash: 6789126880004368649 }, []), [Copy(7), Constant(Usize, 1)])
2 Assign(11, VariantOf(Copy(10)))
2 Switch(Copy(11), [Arm { keys: [0], body: .. }, Arm { keys: [1], body: .. }], ..)
2 case [0]:
2 case [1]:
3 Call(12, Function(ItemId { hash: 138411852230245910 }, []), [])
3 Unreachable
2 default:
3 Unreachable
2 Assign(13, Extract(Copy(10), 0, 0))
2 Assign(14, Operand(Copy(7)))""")
items = header.split("variables: [", 1)[1].split("], entry:", 1)[0].split(", ")
scalar = {"Usize": "usize", "RawPointer": "raw_pointer", "NonNull": "non_null", "Unit": "unit", "Bool": "bool"}
def convert(ty):
    if ty in scalar:
        return scalar[ty]
    if term := re.fullmatch(r"Term\((\d+)\)", ty):
        return f"(generic {term[1]})"
    if name := re.fullmatch(r"Int\(([UI]\d+)\)", ty):
        return f"(int {name[1].lower()})"
    raise ValueError(ty)
types = ["(generic 11)", *map(convert, items)]
names = sorted(set(re.findall(r"\(int ([ui]\d+)\)", " ".join(types))))
print("-- SPDX-License-Identifier: Apache-2.0")
print("-- Local types of the exact optimized rt_f13, including its parameter.")
print("from RattleLanguage.Syntax use Ty, bool, generic, int, non_null, raw_pointer, unit, usize, " + ", ".join(names))
print("from std.List use List, [], ◌∷◌")
print("abbrev pub types : List Ty\ntypes = [")
print(",\n".join("    " + ", ".join(types[i:i+10]) for i in range(0, len(types), 10)))
print("]")
