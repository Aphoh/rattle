# SPDX-License-Identifier: Apache-2.0
"""Quote the optimized Table::new in the pinned compiler dump."""
import argparse
import gzip
import hashlib
from pathlib import Path
import re
import runpy

CAPTURE_HASH = "d0e260b6e949a9845a845ce2e1cb12e0aef5fba4794c9c2be04754e8fb6e432f"
FUNCTION = "after rt_f28 24ef6f9b11240ea6 lean_inflate::table::impl-Table::new []"


def quote(path, helpers):
    raw = gzip.decompress(path.read_bytes()) if path.suffix == ".gz" else path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != CAPTURE_HASH:
        raise ValueError("unexpected MIR capture")
    _, body = re.split(r"(?m)^" + re.escape(FUNCTION) + r" ", raw.decode(), maxsplit=1)
    header, *lines = body.split("\nafter ", 1)[0].splitlines()
    fields = re.fullmatch(
        r"Function \{ generics: Generics \{ parameter_count: 0, terms: \[(.*)\] \}, "
        r"parameters: \[\], result: (Term\(\d+\)), variables: \[(.*)\], entry: Start, body: \.\. \}",
        header,
    )
    if fields is None:
        raise ValueError("unexpected Table::new metadata")

    ty, op = helpers["ty"], helpers["op"]
    pieces, listing = helpers["pieces"], helpers["listing"]
    sequence = helpers["sequence"]

    def term(text):
        if match := re.fullmatch(r"Type\((.*)\)", text):
            return f"(type_term {ty(match[1])})"
        if match := re.fullmatch(r"Named\(ItemId \{ hash: (\d+) \}, \[\]\)", text):
            return f"(named_term {match[1]} [])"
        if match := re.fullmatch(r"FixedArray\((Term\(\d+\)), (\d+)\)", text):
            return f"(type_term (array {ty(match[1])} {match[2]}))"
        raise ValueError(text)

    def statement(line):
        if match := re.fullmatch(r"0 Assign\((\d+), (.*)\)", line):
            local, value = match.groups()
            if repeated := re.fullmatch(r"Intrinsic\(Repeat\((Term\(\d+\))\), \[(.*)\]\)", value):
                array, operands = repeated.groups()
                rhs = f"(intrinsic (repeat {ty(array)}) {listing([op(x) for x in pieces(operands)])})"
            else:
                rhs = helpers["rvalue"](value)
            return f"assign {local} {rhs}"
        if match := re.fullmatch(r"0 Return\((.*)\)", line):
            return f"return {op(match[1])}"
        raise ValueError(line)

    types = listing([ty(text) for text in pieces(fields[3])])
    terms = listing([term(text) for text in pieces(fields[1])])
    stmts = [statement(line) for line in lines]
    if [line.split(" ", 3)[:3] for line in stmts[:5]] != [
        ["assign", str(i), "(intrinsic"] for i in range(5)
    ]:
        raise ValueError("unexpected Code::new prefix")

    return f"""-- SPDX-License-Identifier: Apache-2.0
-- Generated from the retained optimized MIR dump by quote-table-new.py.
from RattleLanguage.Syntax use Body, Generics, Ty, array, assign, constant, construct,
    copy, generic, int, intrinsic, named_term, repeat, return, skip, type_term, u8, u16, u32,
    usize, ◌⨾◌
from std.List use List, [], ◌∷◌

abbrev pub generics : Generics
generics = record {{ parameter_count = 0; terms = {terms} }}

abbrev pub types : List Ty
types = {types}

abbrev pub result : Ty
result = {ty(fields[2])}

abbrev pub array_prefix : Body
array_prefix = {sequence(stmts[:5])}

abbrev pub body : Body
body = {sequence(stmts)}
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("capture", type=Path)
    parser.add_argument("--check", type=Path)
    args = parser.parse_args()
    helpers = runpy.run_path(str(Path(__file__).with_name("quote-take-zeroed.py")))
    result = quote(args.capture, helpers)
    if args.check:
        if args.check.read_text() != result:
            raise ValueError("Table::new quotation differs from captured MIR")
        print("quoted Table::new MIR: passed")
    else:
        print(result, end="")


if __name__ == "__main__":
    main()
