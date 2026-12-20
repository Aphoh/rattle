"""Check the touched second-read EOF and decoder-call statements."""
from pathlib import Path
import gzip
import hashlib
import sys

source = Path(sys.argv[1])
capture = source.read_bytes()
if source.suffix == ".gz":
    capture = gzip.decompress(capture)
assert hashlib.sha256(capture).hexdigest() == "d0e260b6e949a9845a845ce2e1cb12e0aef5fba4794c9c2be04754e8fb6e432f"
main = capture.decode().split("after rt_f0 ", 1)[1].split("\nafter ", 1)[0]
assert "4 WithStorage(2, Term(3), ..)" in main
assert """6 Assign(325, Intrinsic(SystemCall(read), [Constant(Int(U32), 0), Copy(324), Copy(322)]))
6 Assign(326, Binary(Lt, Isize, Copy(325), Constant(Isize, 0)))
6 Cond(Copy(326), .., ..)""" in main
assert """6 if false:
6 Assign(335, Cast(Isize, Usize, Copy(325)))
6 Assign(336, Binary(Eq, Usize, Copy(335), Constant(Usize, 0)))
6 Cond(Copy(336), .., ..)
6 if true:
7 Block(..)
8 Assign(337, Binary(Eq, Usize, Copy(22), Constant(Usize, 0)))
8 Assign(338, Binary(BitAnd, Bool, Constant(Bool, 1), Copy(337)))
8 Cond(Copy(338), .., ..)
8 if true:
9 Store(Place { pointer: Copy(2), ty: Term(3), projections: [Field(0, 0), Field(0, 2)] }, Copy(22))
9 Exit(0)
8 if false:
8 Assign(339, Load(Place { pointer: Copy(2), ty: Term(3), projections: [Field(0, 0), Field(0, 2)] }))
8 Assign(340, Binary(Le, Usize, Copy(339), Copy(22)))
8 Cond(Copy(340), .., ..)
8 if true:
9 Exit(0)
8 if false:
8 Store(Place { pointer: Copy(2), ty: Term(3), projections: [Field(0, 0), Field(0, 2)] }, Copy(22))
7 Assign(341, Load(Place { pointer: Copy(2), ty: Term(3), projections: [] }))
7 Assign(334, Operand(Constant(Int(U32), 1)))
7 Exit(1)
6 if false:
6 Assign(22, Binary(Add(Strict), Usize, Copy(22), Copy(335)))
3 Switch(Copy(334), [Arm { keys: [1], body: .. }], ..)
3 case [1]:
3 default:
4 Return(Constant(Int(U8), 1))
3 Assign(342, Extract(Copy(341), 0, 0))
3 Assign(343, Extract(Copy(342), 0, 0))
3 Assign(344, Extract(Copy(342), 0, 1))
3 Assign(345, Extract(Copy(342), 0, 2))
3 Assign(346, Construct(Term(6), 0, [Copy(343), Copy(345)]))
3 Call(347, Function(ItemId { hash: 17962568987486147930 }, []), [Copy(346)])""" in main
decoder = capture.decode().split("after rt_f13 ", 1)[1].splitlines()[0]
assert decoder.startswith("f947dd53088f555a decompress::decode")
assert "parameters: [Term(11)], result: Term(4)" in decoder
assert "Named(ItemId { hash: 17723169604853152851 }, [3])" in decoder
assert "Named(ItemId { hash: 12759133523821173070 }, [0])" in decoder
print("Checked zero input reply, descriptor trim and exact decoder invocation.")
