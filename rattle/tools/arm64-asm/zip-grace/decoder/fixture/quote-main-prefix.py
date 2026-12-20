# SPDX-License-Identifier: Apache-2.0
"""Quote the first-call zipper from the retained post-rewrite MIR capture."""
import argparse
import gzip
import hashlib
from pathlib import Path
import re

MIR_SHA256 = "d0e260b6e949a9845a845ce2e1cb12e0aef5fba4794c9c2be04754e8fb6e432f"


def quote(path: Path) -> str:
    payload = gzip.decompress(path.read_bytes()) if path.suffix == ".gz" else path.read_bytes()
    if hashlib.sha256(payload).hexdigest() != MIR_SHA256:
        raise ValueError("the capture differs from the pinned MIR")
    lines = payload.decode().splitlines()
    indices = [i for i, line in enumerate(lines) if line.startswith(
        "after rt_f0 99f2443abf5b7e5b decompress::main [] Function {"
    )]
    if len(indices) != 1:
        raise ValueError("expected a unique specialised rt_f0")
    index = indices[0]
    header = lines[index]
    if "parameter_count: 0, terms: [" not in header or (
        "parameters: [], result: Int(U8), "
        "variables: [NonNull, NonNull, NonNull, NonNull, RawPointer,"
    ) not in header:
        raise ValueError("entry signature or local types changed")

    end = next((i for i in range(index + 1, len(lines)) if lines[i].startswith("after ")), len(lines))
    read_operations = (
        "6 Assign(322, Binary(Sub(Strict), Usize, Copy(320), Copy(22)))",
        "8 Assign(324, Intrinsic(WithAddr, [Copy(321), Constant(Usize, 1)]))",
        "6 Assign(325, Intrinsic(SystemCall(read), [Constant(Int(U32), 0), Copy(324), Copy(322)]))",
        "3 Assign(346, Construct(Term(6), 0, [Copy(343), Copy(345)]))",
        "3 Call(347, Function(ItemId { hash: 17962568987486147930 }, []), [Copy(346)])",
    )
    if any(lines[index:end].count(operation) != 1 for operation in read_operations):
        raise ValueError("the optimized rt_f0 stdin expressions or decoder call changed")

    decoder_header = (
        "after rt_f13 f947dd53088f555a decompress::decode [] Function {"
    )
    decoder = [i for i, line in enumerate(lines) if line.startswith(decoder_header)]
    if len(decoder) != 1:
        raise ValueError("expected a unique specialised rt_f13")
    decoder_start = decoder[0] + 1
    sizing = (
        "0 Assign(1, Extract(Copy(0), 0, 1))",
        "0 Assign(2, Binary(Mul(Saturating), Usize, Copy(1), Constant(Usize, 1032)))",
        "0 Assign(3, Extract(Copy(0), 0, 1))",
        "0 Assign(4, Binary(Mul(Saturating), Usize, Copy(3), Constant(Usize, 4)))",
        "0 Assign(5, Binary(Add(Saturating), Usize, Copy(4), Constant(Usize, 65536)))",
        "0 Loop(..)",
        "1 WithStorage(6, Term(3), ..)",
        "2 Assign(7, Binary(Min(Strict), Usize, Copy(5), Copy(2)))",
        "2 Assign(8, Binary(Gt, Usize, Copy(7), Constant(Usize, 9223372036854775807)))",
        "2 Cond(Copy(8), .., ..)",
        "2 if true:",
        "3 Call(9, Function(ItemId { hash: 138411852230245910 }, []), [])",
        "3 Unreachable",
        "2 if false:",
        "2 Call(10, Function(ItemId { hash: 6789126880004368649 }, []), [Copy(7), Constant(Usize, 1)])",
    )
    if tuple(lines[decoder_start:decoder_start + len(sizing)]) != sizing:
        raise ValueError("the optimized rt_f13 size calculation or first allocation changed")

    by_depth: dict[int, list[str]] = {}
    storage = re.compile(r"WithStorage\((\d+), Term\((\d+)\), \.\.\)")
    static = re.compile(r"Assign\((\d+), StaticPointer\(ItemId \{ hash: (\d+) \}\)\)")
    callee = re.compile(
        r"Call\((\d+), Function\(ItemId \{ hash: (\d+) \}, \[\]\), "
        r"\[Constant\(Usize, (\d+)\), Constant\(Usize, (\d+)\), Constant\(Usize, (\d+)\)\]\)"
    )
    static_id = None
    for row in lines[index + 1:]:
        depth_text, raw = row.split(" ", 1)
        if not depth_text.isdecimal():
            raise ValueError("left rt_f0 before its first call")
        depth = int(depth_text)
        child = f"(body{depth + 1} r)"
        body = by_depth.setdefault(depth, [])
        if match := storage.fullmatch(raw):
            local, term = map(int, match.groups())
            if term != 3:
                raise ValueError("the storage type is no longer generic term 3")
            body.append(f"with_storage {local} storage_type {child}")
        elif raw == "Block(..)":
            body.append(f"block {child}")
        elif match := static.fullmatch(raw):
            local, static_id = map(int, match.groups())
            if (local, static_id) != (3, 0x5A73A25AD27E270E):
                raise ValueError("static assignment differs from the first-call projection")
            body.append("static_statement")
        elif match := callee.fullmatch(raw):
            if tuple(map(int, match.groups())) != (4, 0x33F1FCA738B97989, 524288, 524288, 1):
                raise ValueError("first call differs from the first-call projection")
            body.append("take_statement")
            break
        else:
            raise ValueError(f"unsupported statement before the first call: {row}")

    if static_id is None or sorted(by_depth) != list(range(8)) or by_depth[7] != ["take_statement"]:
        raise ValueError("the capture does not reach the first call at depth 7")

    quoted = [
        "-- SPDX-License-Identifier: Apache-2.0",
        "-- Generated by quote-prefix.py from the retained optimiser capture.",
        "from Prim.Native.Nat use ℕ",
        "from RattleLanguage.Syntax use Body, Ty, block, generic, with_storage, ◌⨾◌",
        "from ZipGraceMainFirstCall use static_statement, take_statement",
        "",
        "abbrev pub storage_type : Ty",
        "storage_type = generic 3",
        "",
        "abbrev pub static_id : ℕ",
        f"static_id = 0x{static_id:016x}",
        "",
        "-- The suffix at each depth stays a parameter.",
        "pub record Remainders : Type 0 where",
        *[f"    pub depth{i} : Body" for i in range(8)],
    ]
    for depth in reversed(range(8)):
        name = f"body{depth}" if depth else "main_body_prefix"
        statements = " ⨾ ".join(by_depth[depth] + [f"r.depth{depth}"])
        quoted += ["", f"abbrev pub {name} : Remainders → Body", f"{name} r = {statements}"]
    return "\n".join(quoted) + "\n"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("capture", type=Path)
    parser.add_argument("--check", type=Path)
    args = parser.parse_args()
    output = quote(args.capture)
    if args.check is None:
        print(output, end="")
    elif args.check.read_text() != output:
        raise SystemExit(f"{args.check} differs from the generated prefix")
