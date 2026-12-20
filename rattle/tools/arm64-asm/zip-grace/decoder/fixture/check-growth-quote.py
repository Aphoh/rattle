"""Check the covered control edges against the pinned optimized MIR."""
from pathlib import Path
import gzip
import hashlib
import sys

path = Path(sys.argv[1])
raw = gzip.decompress(path.read_bytes()) if path.suffix == ".gz" else path.read_bytes()
assert hashlib.sha256(raw).hexdigest() == "d0e260b6e949a9845a845ce2e1cb12e0aef5fba4794c9c2be04754e8fb6e432f"
parts = raw.decode().split("\nafter ")
main = next(it for it in parts if it.startswith("rt_f0 "))
zeroed = next(it for it in parts if it.startswith("rt_f11 5e37d2ed51b76909 "))

# Each span is contiguous. Large unselected bodies are parameters in the proof.
slices = (
    """6 Assign(24, Binary(Sub(Strict), Usize, Copy(23), Copy(22)))
6 Assign(25, Binary(Lt, Usize, Copy(24), Constant(Usize, 262144)))
6 Cond(Copy(25), .., ..)
6 if true:
7 Assign(26, Binary(Max(Strict), Usize, Copy(22), Constant(Usize, 268435456)))
7 Block(..)
8 WithStorage(27, Term(3), ..)
9 Assign(28, Load(Place { pointer: Copy(2), ty: Term(3), projections: [Field(0, 0), Field(0, 2)] }))
9 Assign(29, Unary(Not, Usize, Copy(28)))
9 Assign(30, Binary(Gt, Usize, Copy(26), Copy(29)))
9 Cond(Copy(30), .., ..)
9 if true:
10 Call(31, Function(ItemId { hash: 138411852230245910 }, []), [])
10 Unreachable
9 if false:
9 Assign(32, Binary(Add(Strict), Usize, Copy(28), Copy(26)))
9 Block(..)
10 Assign(33, Load(Place { pointer: Copy(2), ty: Term(3), projections: [Field(0, 0), Field(0, 1)] }))
10 Assign(34, Binary(Le, Usize, Copy(32), Copy(33)))
10 Cond(Copy(34), .., ..)
10 if true:
10 if false:
11 Assign(35, Binary(Lt, Usize, Copy(26), Copy(28)))
11 Cond(Copy(35), .., ..)
11 if true:
11 if false:
12 Assign(36, Binary(Gt, Usize, Copy(32), Constant(Usize, 9223372036854775807)))
12 Cond(Copy(36), .., ..)
12 if true:
13 Call(37, Function(ItemId { hash: 138411852230245910 }, []), [])
13 Unreachable
12 if false:
12 Call(38, Function(ItemId { hash: 3743050560463010185 }, []), [Copy(32), Copy(32), Constant(Usize, 1)])
12 Call(39, Function(ItemId { hash: 2539694742988474131 }, []), [Copy(38), Copy(32)])
12 Assign(40, Intrinsic(Addr, [Copy(38)]))
12 Assign(41, Binary(Ne, Usize, Copy(40), Constant(Usize, 0)))
12 Cond(Copy(41), .., ..)
12 if true:""",
    """12 if false:
12 Assign(177, Binary(Gt, Usize, Copy(32), Constant(Usize, 9223372036854775807)))
12 Cond(Copy(177), .., ..)
12 if true:
13 Call(178, Function(ItemId { hash: 138411852230245910 }, []), [])
13 Unreachable
12 if false:
12 Call(179, Function(ItemId { hash: 6789126880004368649 }, []), [Copy(32), Constant(Usize, 1)])""",
)
cursor = 0
for segment in slices:
    at = main.find("\n" + segment + "\n", cursor)
    assert at >= 0, segment
    cursor = at + len(segment)

assert """4 Assign(13, Binary(Lt, Usize, Copy(0), Constant(Usize, 1568768)))
4 Cond(Copy(13), .., ..)
4 if true:
5 Assign(14, Operand(Constant(Usize, 0)))
4 if false:
5 Assign(14, Operand(Constant(Usize, 4096)))
4 Call(15, Function(ItemId { hash: 3481738092713001896 }, []), [Copy(5), Copy(0), Copy(1), Copy(14)])""" in zeroed

print("Checked the pinned main growth path and take_zeroed mapping call.")

assert """12 Assign(180, VariantOf(Copy(179)))
12 Switch(Copy(180), [Arm { keys: [0], body: .. }, Arm { keys: [1], body: .. }], ..)
12 case [0]:
12 case [1]:
13 Call(181, Function(ItemId { hash: 138411852230245910 }, []), [])
13 Unreachable
12 default:
13 Unreachable
12 Assign(182, Extract(Copy(179), 0, 0))
12 Assign(183, Construct(Term(1), 0, []))
12 Assign(184, Binary(Min(Strict), Usize, Copy(28), Copy(32)))""" in main
assert "15 Bulk(195, CopyNonoverlapping, [Copy(182), Copy(187), Copy(184)])" in main
assert """12 Assign(203, Construct(Term(4), 0, [Copy(182), Copy(32), Copy(32)]))
12 Assign(204, Construct(Term(3), 0, [Copy(203), Copy(183)]))
12 Store(Place { pointer: Copy(2), ty: Term(3), projections: [] }, Copy(204))
12 Exit(0)""" in main
assert """4 Assign(16, Intrinsic(Addr, [Copy(15)]))
4 Assign(17, Binary(Eq, Usize, Copy(16), Constant(Usize, 0)))
4 Cond(Copy(17), .., ..)
4 if true:
5 Exit(1)
4 if false:
5 Exit(2)""" in zeroed
assert """1 Assign(187, Construct(Term(2), 0, [Copy(15)]))
0 Return(Copy(187))""" in zeroed

header = zeroed.splitlines()[0]
variables = header.split("variables: [", 1)[1].split("], entry:", 1)[0].split(", ")
scalars = {
    "NonNull": "non_null", "RawPointer": "raw_pointer", "Usize": "usize",
    "Bool": "bool", "Unit": "unit",
}
terms = ["usize", "usize"] + [scalars.get(ty, "(generic " + ty[5:-1] + ")") for ty in variables]
table = Path(sys.argv[2])
actual = table.read_text().split("types = [", 1)[1].split("]", 1)[0].replace("\n", "")
assert [ty.strip() for ty in actual.split(",")] == terms
