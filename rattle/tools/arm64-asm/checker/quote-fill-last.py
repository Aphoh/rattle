#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Quote the optimized Bits::fill_last MIR and refuse unfamiliar forms."""

import argparse
import gzip
from pathlib import Path
import re
import runpy

FUNCTION = "common::bits::impl-Bits::fill_last"
ITEM = "d62595dfa6aa0833"


def quote(raw, helpers):
    ty, op = helpers["ty"], helpers["op"]
    pieces, listing, place = helpers["pieces"], helpers["listing"], helpers["place"]
    sequence = helpers["sequence"]

    def operands(text):
        return listing([op(item) for item in pieces(text)] if text else [])

    def term(text):
        if match := re.fullmatch(r"Type\((.*)\)", text):
            return f"(type_term {ty(match[1])})"
        if match := re.fullmatch(r"Named\(ItemId \{ hash: (\d+) \}, \[(.*)\]\)", text):
            arguments = pieces(match[2]) if match[2] else []
            if any(not arg.isdecimal() for arg in arguments):
                raise ValueError(f"unsupported generic argument in {text}")
            return f"(named_term {match[1]} {listing(arguments)})"
        if match := re.fullmatch(r"FixedArray\((Term\(\d+\)), (\d+)\)", text):
            return f"(type_term (array {ty(match[1])} {match[2]}))"
        raise ValueError(f"unsupported term {text}")

    def rvalue(text):
        if match := re.fullmatch(r"Extract\((.*), (\d+), (\d+)\)", text):
            return f"(extract {op(match[1])} {match[2]} {match[3]})"
        if match := re.fullmatch(r"Intrinsic\(Repeat\((Term\(\d+\))\), \[(.*)\]\)", text):
            return f"(intrinsic (repeat {ty(match[1])}) {operands(match[2])})"
        if text.startswith("Cast("):
            src, dst, value = pieces(text[5:-1])
            return f"(cast {ty(src)} {ty(dst)} {op(value)})"
        if text.startswith("Binary("):
            kind, type_text, lhs, rhs = pieces(text[7:-1])
            if kind in ("BitOr", "Min(Strict)"):
                operation = {"BitOr": "bit_or", "Min(Strict)": "(min strict)"}[kind]
                return f"(binary {operation} {ty(type_text)} {op(lhs)} {op(rhs)})"
        return helpers["rvalue"](text)

    start = re.compile(rf"(?m)^after rt_f\d+ {ITEM} {re.escape(FUNCTION)} \[\] ")
    entries = list(start.finditer(raw))
    if len(entries) != 1:
        raise ValueError("expected one optimized instance of Bits::fill_last")
    header, *lines = raw[entries[0].end():].split("\nafter ", 1)[0].splitlines()
    fields = re.fullmatch(
        r"Function \{ generics: Generics \{ parameter_count: 0, terms: \[(.*)\] \}, "
        r"parameters: \[(.*)\], result: (Term\(\d+\)), variables: \[(.*)\], entry: Start, body: \.\. \}",
        header,
    )
    if fields is None:
        raise ValueError("unexpected Bits::fill_last metadata")
    rows = []
    for line in lines:
        depth, text = line.split(" ", 1)
        rows.append((int(depth), text))
    cursor = 0

    def marker(expected):
        nonlocal cursor
        if cursor >= len(rows) or rows[cursor] != expected:
            raise ValueError(f"expected MIR branch marker {expected}")
        cursor += 1

    def body(depth):
        nonlocal cursor
        instructions = []
        while cursor < len(rows) and rows[cursor][0] == depth:
            text = rows[cursor][1]
            if text in ("if true:", "if false:"):
                break
            cursor += 1
            if match := re.fullmatch(r"WithStorage\((\d+), (Term\(\d+\)), \.\.\)", text):
                instructions.append(f"with_storage {match[1]} {ty(match[2])} {sequence(body(depth + 1))}")
            elif match := re.fullmatch(r"Cond\((.*), \.\., \.\.\)", text):
                marker((depth, "if true:"))
                yes = sequence(body(depth + 1))
                marker((depth, "if false:"))
                no = sequence(body(depth + 1))
                instructions.append(f"Statement.cond {op(match[1])} {yes} {no}")
            elif match := re.fullmatch(r"Assign\((\d+), (.*)\)", text):
                instructions.append(f"assign {match[1]} {rvalue(match[2])}")
            elif match := re.fullmatch(r"Store\((.*)\)", text):
                address, value = pieces(match[1])
                instructions.append(f"store {place(address)} {op(value)}")
            elif match := re.fullmatch(r"Bulk\((\d+), CopyNonoverlapping, \[(.*)\]\)", text):
                instructions.append(f"bulk {match[1]} copy_nonoverlapping {operands(match[2])}")
            elif match := re.fullmatch(
                r"Call\((\d+), Function\(ItemId \{ hash: (\d+) \}, \[\]\), \[(.*)\]\)", text
            ):
                instructions.append(f"call {match[1]} (function {match[2]} []) {operands(match[3])}")
            elif text == "Unreachable":
                instructions.append("unreachable")
            elif match := re.fullmatch(r"Return\((.*)\)", text):
                instructions.append(f"return {op(match[1])}")
            else:
                raise ValueError(f"unsupported MIR statement {text}")
        return instructions

    statements = body(0)
    if cursor != len(rows):
        raise ValueError(f"unconsumed optimized MIR line {cursor + 1}")
    terms = listing([term(item) for item in pieces(fields[1])])
    parameters = listing([ty(item) for item in pieces(fields[2])])
    result = ty(fields[3])
    variables = listing([ty(item) for item in pieces(fields[4])])
    return f"""-- SPDX-License-Identifier: Apache-2.0
-- Generated by quote-fill-last.py from the optimized MIR.
from RattleLanguage.Syntax use Body, Function, Generics, Statement, Ty,
    add, address_of, array, assign, binary, bit_or, bulk, call, cast, constant, construct, copy,
    copy_nonoverlapping, deref, div, extract, field_of, function, further, generic, gt, i32,
    int, intrinsic, load, min, named_term, ne, non_null, raw_pointer, repeat, return, shl,
    skip, static_pointer, store, strict, sub, mul, type_term, u8, u16, u32, u64, unreachable,
    usize, with_storage, ◌⨾◌
from std.List use List, [], ◌∷◌

abbrev pub generics : Generics
generics = record {{ parameter_count = 0; terms = {terms} }}

abbrev pub types : List Ty
types = {variables}

abbrev pub body : Body
body = {sequence(statements)}

abbrev pub fill_last : Function
fill_last = record {{
    generics = generics; parameters = {parameters}; result = {result};
    variables = types; body = body;
}}
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("capture", type=Path)
    parser.add_argument("--check", type=Path)
    args = parser.parse_args()
    helper_file = Path(__file__).resolve().parents[1] / "zip-grace/decoder/fixture/quote-take-zeroed.py"
    helpers = runpy.run_path(str(helper_file))
    raw = args.capture.read_bytes()
    if args.capture.suffix == ".gz":
        raw = gzip.decompress(raw)
    text = quote(raw.decode(), helpers)
    if args.check is None:
        print(text, end="")
    elif args.check.read_text(encoding="utf-8") != text:
        parser.exit(1, "the Bits::fill_last MIR quotation differs from the capture\n")
    else:
        print("quoted Bits::fill_last MIR: passed")


if __name__ == "__main__":
    main()
