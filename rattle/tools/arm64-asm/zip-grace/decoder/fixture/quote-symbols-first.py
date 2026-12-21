# SPDX-License-Identifier: Apache-2.0
"""Quote the first root lookup and consume blocks of pinned optimized rt_f20."""
import argparse
import gzip
import hashlib
from pathlib import Path
import re
import runpy

FUNCTION = "after rt_f20 b64aeddb36c9a392 lean_inflate::symbols::symbols []"
CAPTURE_HASH = "d0e260b6e949a9845a845ce2e1cb12e0aef5fba4794c9c2be04754e8fb6e432f"


def quote(path, helpers):
    data = path.read_bytes()
    if path.suffix == ".gz":
        data = gzip.decompress(data)
    if hashlib.sha256(data).hexdigest() != CAPTURE_HASH:
        raise ValueError("unexpected MIR capture")
    text = data.decode().split("\n" + FUNCTION + " ", 1)[1].split("\nafter ", 1)[0]
    header, *rows = text.splitlines()
    sig = re.fullmatch(
        r"Function \{ generics: Generics \{ parameter_count: 0, terms: \[(.*)\] \}, "
        r"parameters: \[(.*)\], result: (Term\(\d+\)), variables: \[(.*)\], entry: Start, body: \.\. \}",
        header,
    )
    if sig is None:
        raise ValueError("unexpected symbols function metadata")

    ty, op = helpers["ty"], helpers["op"]
    pieces, listing = helpers["pieces"], helpers["listing"]
    sequence = helpers["sequence"]

    def term(text):
        if text.startswith("Type("):
            return f"(type_term {ty(text[5:-1])})"
        if match := re.fullmatch(r"Named\(ItemId \{ hash: (\d+) \}, \[(.*)\]\)", text):
            args = listing(pieces(match[2]) if match[2] else [])
            return f"(named_term {match[1]} {args})"
        if match := re.fullmatch(r"FixedArray\((Term\(\d+\)), (\d+)\)", text):
            return f"(type_term (array {ty(match[1])} {match[2]}))"
        raise ValueError(text)

    def assignment(row):
        match = re.fullmatch(r"\d+ Assign\((\d+), (.*)\)", row)
        if match is None:
            raise ValueError(row)
        local, rhs = match.groups()
        if extract := re.fullmatch(r"Extract\((.*), (\d+), (\d+)\)", rhs):
            result = f"(extract {op(extract[1])} {extract[2]} {extract[3]})"
        elif cast := re.fullmatch(r"Cast\((.*)\)", rhs):
            source, destination, value = pieces(cast[1])
            result = f"(cast {ty(source)} {ty(destination)} {op(value)})"
        else:
            result = helpers["rvalue"](rhs)
        return f"assign {local} {result}"

    def assigns(start, locals):
        end = start + len(locals)
        quoted = [assignment(row) for row in rows[start:end]]
        if [int(row.split(" ", 2)[1]) for row in quoted] != locals:
            raise ValueError(f"unexpected locals in rows {start}:{end}")
        return quoted

    root = assigns(70, [64, 65, 66])
    branch = assigns(76, [68, 69])
    if rows[73:76] != ["5 Block(..)", "6 WithStorage(67, Term(11), ..)", "7 Block(..)"]:
        raise ValueError("unexpected root selection nesting")
    if rows[78:83] != [
        "8 Cond(Copy(69), .., ..)", "8 if true:", "9 Assign(70, Operand(Copy(66)))",
        "9 Exit(0)", "8 if false:",
    ]:
        raise ValueError("unexpected direct root branch")
    on_root = [assignment(rows[80]), "exit 0"]
    on_link = assigns(83, [71, 72, 73, 74, 75, 76, 70])
    select = branch + [f"Statement.cond (copy 69) {sequence(on_root)} skip"] + on_link
    guard = assigns(91, [77, 78, 79])
    if rows[90] != "7 Block(..)" or rows[94:97] != ["8 Cond(Copy(79), .., ..)", "8 if true:", "8 if false:"]:
        raise ValueError("unexpected consume branch")
    consume = assigns(97, [80, 81, 82, 83])
    if not rows[101].startswith("9 Assign(84, "):
        raise ValueError("unexpected consumed endpoint")
    # Close both paths at the cut. The insufficient-bits path is exactly empty
    # at this cut, while the later symbol classification is outside the quote.
    guarded = guard + [f"Statement.cond (copy 79) skip {sequence(consume)}"]
    scoped = sequence([f"block {sequence(select)}", f"block {sequence(guarded)}"])
    storage = sequence([f"with_storage 67 (generic 11) {scoped}"])
    prefix = root + [f"block {storage}"]

    ts = listing([term(t) for t in pieces(sig[1])])
    parameters = listing([ty(t) for t in pieces(sig[2])])
    result = ty(sig[3])
    variables = listing([ty(t) for t in pieces(sig[4])])
    fragments = {
        "root_index": root[:2],
        "root_load": root[2:],
        "root_lookup": root,
        "direct_and_link_selection": select,
        "linked_after_row": on_link[2:],
        "linked_after_cast": on_link[3:],
        "linked_after_div": on_link[4:],
        "linked_after_rem": on_link[5:],
        "linked_entry_load": on_link[-1:],
        "count_guard": guard,
        "consume_selected": consume,
        "through_first_consume": prefix,
    }
    output = f"""-- SPDX-License-Identifier: Apache-2.0
-- Generated from pinned optimized rt_f20 by quote-symbols-first.py.
from RattleLanguage.Syntax use Body, Generics, Rvalue, Statement, Ty, array, assign, binary, block,
    cast, constant, copy, deref, div, element_of, exit, extract, field_of, generic, gt, int,
    load, lt, named_term, non_null, operand, raw_pointer, rem, shr, skip, strict, sub,
    type_term, u8, u16, u32, u64, usize, with_storage, ◌⨾◌
from std.List use List, [], ◌++◌, ◌∷◌

abbrev pub generics : Generics
generics = record {{ parameter_count = 0; terms = {ts} }}

abbrev pub parameters : List Ty
parameters = {parameters}

abbrev pub result : Ty
result = {result}

abbrev pub variables : List Ty
variables = {variables}

abbrev pub locals : List Ty
locals = parameters ++ variables
"""
    assign_linked_entry = "assign 70 "
    if not on_link[-1].startswith(assign_linked_entry):
        raise ValueError("unexpected linked entry destination")
    linked_entry_value = on_link[-1][len(assign_linked_entry):]
    output += f"\nabbrev pub linked_entry_value : Rvalue\nlinked_entry_value = {linked_entry_value}\n"
    for name, statements in fragments.items():
        output += f"\nabbrev pub {name} : Body\n{name} = {sequence(statements)}\n"
    return output


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("capture", type=Path)
    parser.add_argument("--helpers", type=Path, default=Path(__file__).with_name("quote-take-zeroed.py"))
    parser.add_argument("--check", type=Path)
    args = parser.parse_args()
    result = quote(args.capture, runpy.run_path(str(args.helpers)))
    if args.check is None:
        print(result, end="")
    elif result != args.check.read_text():
        raise SystemExit("rt_f20 quotation differs from capture")
    else:
        print("quoted rt_f20 first root lookup and consume: passed")


if __name__ == "__main__":
    main()
