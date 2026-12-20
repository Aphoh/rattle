# SPDX-License-Identifier: Apache-2.0
"""Quote the reached rt_f13 slice from the output allocation through the stored-loop backedge and final branch."""

import argparse
import gzip
import hashlib
from importlib import import_module
from pathlib import Path
import re

mir = import_module("quote-take-zeroed")


def quote(path):
    data = path.read_bytes()
    if path.suffix == ".gz":
        data = gzip.decompress(data)
    if hashlib.sha256(data).hexdigest() != mir.CAPTURE_HASH:
        raise ValueError("unexpected MIR capture")
    rows = data.decode().split("\nafter rt_f13 ", 1)[1].split("\nafter ", 1)[0].splitlines()
    assert rows[0].startswith("f947dd53088f555a decompress::decode [] Function ")
    assert rows[25] == "2 Assign(14, Operand(Copy(7)))"
    assert rows[335] == "19 Bulk(207, CopyNonoverlapping, [Copy(199), Copy(196), Copy(177)])"

    # Omit the branch for a refill with fewer than three bits. The exact
    # conditional stays in the quote, and hitting the omitted branch traps.
    entries = [(int(d), s) for d, s in (row.split(" ", 1) for row in rows[26:145])]
    entries.append((11, "Unreachable"))
    entries.extend((int(d), s) for d, s in (row.split(" ", 1) for row in rows[258:350]))
    # Non-stored block types are outside the selected fixture path.
    entries.append((13, "Unreachable"))
    entries.extend((int(d), s) for d, s in (row.split(" ", 1) for row in rows[1004:1012]))
    # The two table Options are None on this stored-only path.
    def include(start, stop):
        entries.extend((int(d), text) for d, text in
                       (row.split(" ", 1) for row in rows[start:stop]))
    include(1012, 1016)
    entries.append((13, "Unreachable"))
    include(1065, 1071)
    entries.append((13, "Unreachable"))
    include(1120, 1129)
    # Only the normal success arm follows the final stored block.
    include(1248, 1251)
    entries.append((7, "Unreachable"))
    include(1262, 1267)
    entries.append((6, "ReturnProbe"))
    cursor = 0

    def operand(text):
        return mir.op(text)

    def expression(text):
        if match := re.fullmatch(r"VariantAt\((.*)\)", text):
            return f"(variant_at {mir.place(match[1])})"
        if match := re.fullmatch(r"Extract\((.*), (\d+), (\d+)\)", text):
            return f"(extract {operand(match[1])} {match[2]} {match[3]})"
        if match := re.fullmatch(r"Cast\((.*)\)", text):
            source, destination, argument = mir.pieces(match[1])
            return f"(cast {mir.ty(source)} {mir.ty(destination)} {operand(argument)})"
        for variant, constructor in [("BitOr", "bit_or"), ("BitXor", "bit_xor")]:
            if text.startswith(f"Binary({variant}, "):
                _, ty, left, right = mir.pieces(text[7:-1])
                return f"(binary {constructor} {mir.ty(ty)} {operand(left)} {operand(right)})"
        return mir.rvalue(text)

    def branch(depth, name):
        nonlocal cursor
        if cursor == len(entries):
            return ["unreachable"]
        assert entries[cursor] == (depth, name)
        cursor += 1
        return body(depth + 1)

    def body(depth):
        nonlocal cursor
        out = []
        while cursor < len(entries) and entries[cursor][0] == depth:
            _, statement = entries[cursor]
            if statement.endswith(":"):
                break
            cursor += 1
            if statement == "Block(..)":
                out.append(f"block {mir.sequence(body(depth + 1))}")
            elif statement == "Loop(..)":
                out.append(f"loop {mir.sequence(body(depth + 1))}")
            elif match := re.fullmatch(r"WithStorage\((\d+), (Term\(\d+\)), \.\.\)", statement):
                out.append(f"with_storage {match[1]} {mir.ty(match[2])} {mir.sequence(body(depth + 1))}")
            elif match := re.fullmatch(r"Cond\((.*), \.\., \.\.\)", statement):
                yes = mir.sequence(branch(depth, "if true:"))
                no = mir.sequence(branch(depth, "if false:"))
                out.append(f"Statement.cond {operand(match[1])} {yes} {no}")
            elif match := re.fullmatch(r"Switch\((Copy\(\d+\)), .*\)", statement):
                arms = []
                while entries[cursor][0] == depth and entries[cursor][1].startswith("case "):
                    choices = entries[cursor][1].removeprefix("case [").removesuffix("]:")
                    cursor += 1
                    arms.append((choices, mir.sequence(body(depth + 1))))
                fallback = mir.sequence(branch(depth, "default:"))
                cases = f"otherwise {fallback}"
                for choices, case in reversed(arms):
                    cases = f"arm [ {choices} ] {case} ({cases})"
                out.append(f"switch {operand(match[1])} ({cases})")
            elif statement == "ReturnProbe":
                out.append("return (copy probe)")
            elif match := re.fullmatch(r"Assign\((\d+), (.*)\)", statement):
                out.append(f"assign {match[1]} {expression(match[2])}")
            elif match := re.fullmatch(r"Store\((.*)\)", statement):
                target, value = mir.pieces(match[1])
                out.append(f"store {mir.place(target)} {operand(value)}")
            elif match := re.fullmatch(r"Call\((\d+), Function\(ItemId \{ hash: (\d+) \}, \[\]\), \[(.*)\]\)", statement):
                args = mir.listing([operand(arg) for arg in mir.pieces(match[3])] if match[3] else [])
                out.append(f"call {match[1]} (function {match[2]} []) {args}")
            elif match := re.fullmatch(r"Exit\((\d+)\)", statement):
                out.append(f"exit {match[1]}")
            elif statement == "Unreachable":
                out.append("unreachable")
            elif statement == "Bulk(207, CopyNonoverlapping, [Copy(199), Copy(196), Copy(177)])":
                out.append("bulk 207 copy_nonoverlapping [ copy 199, copy 196, copy 177 ]")
            else:
                raise ValueError(statement)
        return out

    result = mir.sequence(body(2))
    assert cursor == len(entries)
    return """-- SPDX-License-Identifier: Apache-2.0
-- Generated by quote-all-stored.py from the pinned optimized rt_f13 capture.
from Prim.Native.Nat use ℕ
from RattleLanguage.Syntax use Body, Statement, add, address_of, arm, assign, binary,
    bit_and, bit_or, bit_xor, block, bulk, call, cast, constant, construct, copy,
    copy_nonoverlapping, deref, div, eq, exit, extract, function, further, ge, generic,
    gt, i32, int, le, load, loop, lt, mul, ne, operand, otherwise, rem, return, shl, shr, skip,
    static_pointer, store, strict, sub, switch, u8, u16, u32, u64, unreachable, variant_at,
    usize, with_storage, ◌⨾◌
from std.List use [], ◌∷◌

abbrev pub all_stored : ℕ → Body
all_stored probe = """ + result + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("capture", type=Path)
    parser.add_argument("--check", type=Path)
    args = parser.parse_args()
    actual = quote(args.capture)
    if args.check is None:
        print(actual, end="")
    elif actual != args.check.read_text():
        raise SystemExit("stored decoder quote differs")
    else:
        print("stored decoder quote: passed")


if __name__ == "__main__":
    main()
