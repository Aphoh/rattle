"""Check the exact inline main release against the pinned optimizer capture."""
# SPDX-License-Identifier: Apache-2.0
import gzip
import hashlib
from pathlib import Path
import sys

path = Path(sys.argv[1])
raw = gzip.decompress(path.read_bytes()) if path.suffix == ".gz" else path.read_bytes()
assert hashlib.sha256(raw).hexdigest() == "d0e260b6e949a9845a845ce2e1cb12e0aef5fba4794c9c2be04754e8fb6e432f"
main = raw.decode().split("after rt_f0 ", 1)[1].split("\nafter ", 1)[0]
assert """15 Bulk(195, CopyNonoverlapping, [Copy(182), Copy(187), Copy(184)])
14 if false:
12 Store(Place { pointer: Copy(2), ty: Term(3), projections: [Field(0, 0), Field(0, 2)] }, Constant(Usize, 0))
12 Assign(196, Load(Place { pointer: Copy(2), ty: Term(3), projections: [Field(0, 0)] }))
12 WithStorage(197, Term(1), ..)
13 Assign(198, Extract(Copy(196), 0, 0))
13 Assign(199, Extract(Copy(196), 0, 1))
13 Block(..)
14 Assign(200, Binary(Eq, Usize, Copy(199), Constant(Usize, 0)))
14 Cond(Copy(200), .., ..)
14 if true:
15 Exit(0)
14 if false:
14 Call(201, Function(ItemId { hash: 10758602520554657347 }, []), [Copy(198), Copy(199), Constant(Usize, 1)])
13 Assign(202, Construct(Term(1), 0, []))
13 Store(Place { pointer: Copy(2), ty: Term(3), projections: [Field(0, 1)] }, Copy(202))
12 Assign(203, Construct(Term(4), 0, [Copy(182), Copy(32), Copy(32)]))
12 Assign(204, Construct(Term(3), 0, [Copy(203), Copy(183)]))
12 Store(Place { pointer: Copy(2), ty: Term(3), projections: [] }, Copy(204))
12 Exit(0)""" in main
print("Checked the pinned main release and grown Vec installation.")
