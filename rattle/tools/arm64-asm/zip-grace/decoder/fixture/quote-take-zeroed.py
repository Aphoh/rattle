# SPDX-License-Identifier: Apache-2.0
"""Quote the exact optimized rt_f11 structured body in the retained compiler dump."""
import argparse
import gzip
import hashlib
from pathlib import Path
import re

CAPTURE_HASH = "d0e260b6e949a9845a845ce2e1cb12e0aef5fba4794c9c2be04754e8fb6e432f"

TYPES = {
    "Usize": "usize",
    "U8": "(int u8)",
    "RawPointer": "raw_pointer",
    "NonNull": "non_null",
    "Bool": "Ty.bool",
    "Unit": "Ty.unit",
}


def ty(text):
    if match := re.fullmatch(r"Int\(([IU]\d+)\)", text):
        return f"(int {match[1].lower()})"
    if match := re.fullmatch(r"Term\((\d+)\)", text):
        return f"(generic {match[1]})"
    return TYPES[text]


def op(text):
    if match := re.fullmatch(r"Copy\((\d+)\)", text):
        return f"(copy {match[1]})"
    if match := re.fullmatch(r"Constant\((.+), (\d+)\)", text):
        return f"(constant {ty(match[1])} {match[2]})"
    raise ValueError(text)


def pieces(text):
    result = []
    start = depth = 0
    for i, character in enumerate(text):
        if character in "([{":
            depth += 1
        elif character in ")]}":
            depth -= 1
        elif character == "," and depth == 0:
            result.append(text[start:i].strip())
            start = i + 1
    return result + [text[start:].strip()]


def listing(text):
    return f"({' ∷ '.join(text + ['[]'])})"


def place(text):
    left, type_text, projections = pieces(text.removeprefix("Place { ").removesuffix(" }"))
    address = f"(deref {op(left.removeprefix('pointer: '))} {ty(type_text.removeprefix('ty: '))})"
    for part in pieces(projections.removeprefix("projections: [").removesuffix("]")):
        if match := re.fullmatch(r"Field\((\d+), (\d+)\)", part):
            address = f"(field_of {address} {match[1]} {match[2]})"
        elif match := re.fullmatch(r"Element\((.*)\)", part):
            address = f"(element_of {address} {op(match[1])})"
        elif match := re.fullmatch(r"Further\((.*)\)", part):
            address = f"(further {address} {op(match[1])})"
        elif part:
            raise ValueError(part)
    return address


def rvalue(text):
    name, body = text.split("(", 1)
    body = body.removesuffix(")")
    if name == "Operand":
        return f"(operand {op(body)})"
    if name in ("AddressOf", "Load"):
        con = "address_of" if name == "AddressOf" else "load"
        return f"({con} {place(body)})"
    args = pieces(body)
    if name == "Unary":
        kind, type_text, source = args
        return f"(unary {kind.lower()} {ty(type_text)} {op(source)})"
    if name == "Construct":
        type_text, variant, array = args
        operands = [] if array == "[]" else [op(x) for x in pieces(array[1:-1])]
        return f"(construct {ty(type_text)} {variant} {listing(operands)})"
    if name == "Binary":
        kind, type_text, lhs, rhs = args
        if match := re.fullmatch(r"(Add|Sub|Mul|Div|Rem|Shr|Shl)\(Strict\)", kind):
            binop = f"({match[1].lower()} strict)"
        else:
            binop = {"BitAnd": "bit_and"}.get(kind, kind.lower())
        return f"(binary {binop} {ty(type_text)} {op(lhs)} {op(rhs)})"
    if name in ("StaticPointer", "ThreadLocalPointer"):
        item_id = re.fullmatch(r'ItemId \{ hash: (\d+) \}', body)[1]
        return f"({'static_pointer' if name == 'StaticPointer' else 'thread_local_pointer'} {item_id})"
    if name == "Intrinsic":
        kind, array = args
        if match := re.fullmatch(r"(Swap|AtomicLoad|CompareExchange)\(AcquireRelease, (\w+)\)", kind):
            constructor = {"Swap": "swap", "AtomicLoad": "atomic_load", "CompareExchange": "compare_exchange"}[match[1]]
            con = f"({constructor} acquire_release {ty(match[2])})"
        else:
            con = {"Addr": "addr", "WithAddr": "with_addr", "UnmapPages": "unmap_pages"}[kind]
        return f"(intrinsic {con} {listing(list(map(op, pieces(array[1:-1]))))})"
    raise ValueError(text)


def sequence(stmts):
    return "(\n    " + "\n    ".join(stmt + " ⨾" for stmt in stmts) + "\n    skip\n)"


def capture(path):
    raw = gzip.decompress(path.read_bytes()) if path.suffix == ".gz" else path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != CAPTURE_HASH:
        raise ValueError("unexpected MIR capture")
    part = raw.decode().split("after rt_f11 ", 1)[1].split("\nafter ", 1)[0].splitlines()
    expected = "5e37d2ed51b76909 alloc::alloc::take_zeroed [] Function "
    assert part[0].startswith(expected)
    assert "parameters: [Usize, Usize], result: Term(2)" in part[0]
    terms = part[0].split("terms: [", 1)[1].split("] }, parameters:", 1)[0]
    def term(text):
        if text.startswith("Type("):
            return f"(type_term {ty(text[5:-1])})"
        if match := re.fullmatch(r"Named\(ItemId \{ hash: (\d+) \}, \[(.*)\]\)", text):
            return f"(named_term {match[1]} {listing(pieces(match[2]) if match[2] else [])})"
        if match := re.fullmatch(r"FixedArray\((Term\(\d+\)), (\d+)\)", text):
            return f"(type_term (array {ty(match[1])} {match[2]}))"
        raise ValueError(text)
    terms = listing([term(t) for t in pieces(terms)])
    variables = part[0].split("variables: [", 1)[1].split("], entry:", 1)[0]
    rows = [(int(d), t) for d, t in (line.split(" ", 1) for line in part[1:])]
    cursor = 0

    def body(depth):
        nonlocal cursor
        steps = []
        while cursor < len(rows) and rows[cursor][0] == depth:
            text = rows[cursor][1]
            if text.endswith(":"):
                break
            cursor += 1
            if text == "Block(..)":
                steps.append(f"block {sequence(body(depth + 1))}")
            elif match := re.fullmatch(r"WithStorage\((\d+), (Term\(\d+\)), \.\.\)", text):
                steps.append(f"with_storage {match[1]} {ty(match[2])} {sequence(body(depth + 1))}")
            elif text == "Loop(..)":
                steps.append(f"loop {sequence(body(depth + 1))}")
            elif match := re.fullmatch(r"Cond\((.*), \.\., \.\.\)", text):
                assert rows[cursor] == (depth, "if true:")
                cursor += 1
                yes = body(depth + 1)
                assert rows[cursor] == (depth, "if false:")
                cursor += 1
                no = body(depth + 1)
                steps.append(f"Statement.cond {op(match[1])} {sequence(yes)} {sequence(no)}")
            elif match := re.fullmatch(r"Switch\((Copy\(\d+\)), .*\)", text):
                cases = []
                while rows[cursor][0] == depth and rows[cursor][1].startswith("case "):
                    keys = rows[cursor][1].removeprefix("case [").removesuffix("]:").split(", ")
                    cursor += 1
                    cases.append((listing(keys), sequence(body(depth + 1))))
                assert rows[cursor] == (depth, "default:")
                cursor += 1
                arms = f"otherwise {sequence(body(depth + 1))}"
                for keys, arm in reversed(cases):
                    arms = f"arm {keys} {arm} ({arms})"
                steps.append(f"switch {op(match[1])} ({arms})")
            elif match := re.fullmatch(r"Assign\((\d+), (.*)\)", text):
                steps.append(f"assign {match[1]} {rvalue(match[2])}")
            elif match := re.fullmatch(r"Bulk\((\d+), FillBytes, \[(.*)\]\)", text):
                steps.append(f"bulk {match[1]} fill_bytes {listing([op(arg) for arg in pieces(match[2])])}")
            elif match := re.fullmatch(r"Store\((.*)\)", text):
                target, source = pieces(match[1])
                steps.append(f"store {place(target)} {op(source)}")
            elif match := re.fullmatch(r"Call\((\d+), Function\(ItemId \{ hash: (\d+) \}, \[\]\), \[(.*)\]\)", text):
                steps.append(f"call {match[1]} (function {match[2]} []) {listing([op(arg) for arg in pieces(match[3])])}")
            elif match := re.fullmatch(r"Exit\((\d+)\)", text):
                steps.append(f"exit {match[1]}")
            elif match := re.fullmatch(r"Return\((.*)\)", text):
                steps.append(f"return {op(match[1])}")
            else:
                raise ValueError(text)
        return steps

    steps = body(0)
    assert cursor == len(rows) 

    return variables, steps, terms

def output(path):
    variables, steps, terms = capture(path)
    out = [
        "-- SPDX-License-Identifier: Apache-2.0",
        "-- Generated by quote-take-zeroed.py from the pinned optimized MIR capture.",
        "from RattleLanguage.Syntax use Body, Statement, Function, Ty,",
        "    acquire_release, add, addr, address_of, arm, assign, atomic_load, binary, block, compare_exchange,",
        "    constant, copy, deref, div, element_of, further, eq, exit, field_of, generic, ge, gt,",
        "    bit_and, bulk, call, construct, fill_bytes, function, int, intrinsic, le, load, loop, lt, mul, ne, non_null, not, operand, otherwise,",
        "    raw_pointer, rem, return, shl, shr, skip, static_pointer, store, strict, sub, swap, switch, thread_local_pointer,",
        "    type_term, named_term, array, u8, unary, unmap_pages, usize, with_addr, with_storage, ◌⨾◌",
        "from std.List use List, [], ◌∷◌",
        "",
        "abbrev pub parameters : List Ty",
        "parameters = usize ∷ usize ∷ []",
        "",
        "abbrev pub variables : List Ty",
        f"variables = {listing([ty(v) for v in pieces(variables)])}",
        "",
        "abbrev pub zeroed_body : Body",
        f"zeroed_body = {sequence(steps)}",
        "",
        "abbrev pub take_zeroed : Function",
        "take_zeroed = record {",
        f"    generics = record {{ parameter_count = 0; terms = {terms} }};",
        "    parameters = parameters; result = generic 2; variables = variables; body = zeroed_body;",
        "}",
    ]
    return "\n".join(out) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("capture", type=Path)
    parser.add_argument("--check", type=Path)
    args = parser.parse_args()
    quoted = output(args.capture)
    if args.check is None:
        print(quoted, end="")
    elif args.check.read_text() != quoted:
        raise ValueError("the quoted take_zeroed MIR differs from the pinned capture")
    else:
        print("quoted take_zeroed MIR: passed")


if __name__ == "__main__":
    main()
