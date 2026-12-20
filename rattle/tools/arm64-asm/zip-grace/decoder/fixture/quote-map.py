# SPDX-License-Identifier: Apache-2.0
"""Quote the exact optimized rt_f5 structured body in the retained compiler dump."""
import argparse
import gzip
import hashlib
from pathlib import Path
import re

CAPTURE_HASH = "d0e260b6e949a9845a845ce2e1cb12e0aef5fba4794c9c2be04754e8fb6e432f"

TYPES = {
    "Usize": "usize",
    "RawPointer": "raw_pointer",
    "NonNull": "non_null",
    "Bool": "Ty.bool",
    "Unit": "Ty.unit",
}


def ty(text):
    if match := re.fullmatch(r"Term\((\d+)\)", text):
        return f"(generic {match[1]})"
    if match := re.fullmatch(r"Int\(U8\)", text):
        return "(int u8)"
    return TYPES[text]


def op(text):
    if match := re.fullmatch(r"Copy\((\d+)\)", text):
        return f"(copy {match[1]})"
    if match := re.fullmatch(r"Constant\((.*), (\d+)\)", text):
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
    if name == "Binary":
        kind, type_text, lhs, rhs = args
        if match := re.fullmatch(r"(Add|Sub|Mul|Div|Rem)\((Strict|Wrapping)\)", kind):
            binop = f"({match[1].lower()} {match[2].lower()})"
        else:
            binop = {"BitAnd": "bit_and"}.get(kind, kind.lower())
        return f"(binary {binop} {ty(type_text)} {op(lhs)} {op(rhs)})"
    if name == "Unary":
        kind, type_text, operand = args
        assert kind == "Not"
        return f"(unary not {ty(type_text)} {op(operand)})"
    if name in ("StaticPointer", "ThreadLocalPointer"):
        constructor = {"StaticPointer": "static_pointer", "ThreadLocalPointer": "thread_local_pointer"}[name]
        item_id = re.fullmatch(r'ItemId \{ hash: (\d+) \}', body)[1]
        return f"({constructor} {item_id})"
    if name == "Intrinsic":
        kind, array = args
        if match := re.fullmatch(r"(Swap|AtomicLoad|AtomicStore)\(AcquireRelease, (\w+)\)", kind):
            constructor = {"Swap": "swap", "AtomicLoad": "atomic_load", "AtomicStore": "atomic_store"}[match[1]]
            con = f"({constructor} acquire_release {ty(match[2])})"
        else:
            con = {"Addr": "addr", "WithAddr": "with_addr", "MapPages": "map_pages"}[kind]
        return f"(intrinsic {con} {listing(list(map(op, pieces(array[1:-1]))))})"
    raise ValueError(text)


def term(text):
    if match := re.fullmatch(r"Type\((.*)\)", text):
        return f"type_term {ty(match[1])}"
    if match := re.fullmatch(r"Named\(ItemId \{ hash: (\d+) \}, \[(.*)\]\)", text):
        indices = pieces(match[2]) if match[2] else []
        return f"named_term {match[1]} {listing(indices)}"
    if match := re.fullmatch(r"FixedArray\(Term\((\d+)\), (\d+)\)", text):
        return f"type_term (array (generic {match[1]}) {match[2]})"
    raise ValueError(text)


def sequence(stmts):
    return "(\n    " + "\n    ".join(stmt + " ⨾" for stmt in stmts) + "\n    skip\n)"


def capture(path):
    raw = gzip.decompress(path.read_bytes()) if path.suffix == ".gz" else path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != CAPTURE_HASH:
        raise ValueError("unexpected MIR capture")
    part = raw.decode().split("after rt_f5 ", 1)[1].split("\nafter ", 1)[0].splitlines()
    expected = "30519e59291ac3a8 heap::alloc::impl-Heaps::map [] Function "
    assert part[0].startswith(expected)
    assert "parameters: [NonNull, Usize, Usize, Usize], result: RawPointer" in part[0]
    terms = part[0].split("parameter_count: 0, terms: [", 1)[1].split("] }, parameters:", 1)[0]
    variables = part[0].split("variables: [", 1)[1].split("], entry:", 1)[0]
    rows = [(int(d), t) for d, t in (line.split(" ", 1) for line in part[1:])]
    cursor = 0
    iteration = None

    def body(depth):
        nonlocal cursor, iteration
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
                assert iteration is None
                iteration = body(depth + 1)
                steps.append("loop iteration_body")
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
            elif match := re.fullmatch(r"Store\((.*)\)", text):
                where, value = pieces(match[1])
                steps.append(f"store {place(where)} {op(value)}")
            elif match := re.fullmatch(r"Call\((\d+), Function\(ItemId \{ hash: (\d+) \}, \[\]\), \[(.*)\]\)", text):
                args = list(map(op, pieces(match[3]))) if match[3] else []
                steps.append(f"Statement.call {match[1]} (function {match[2]} []) {listing(args)}")
            elif match := re.fullmatch(r"Assign\((\d+), (.*)\)", text):
                steps.append(f"assign {match[1]} {rvalue(match[2])}")
            elif match := re.fullmatch(r"Exit\((\d+)\)", text):
                steps.append(f"exit {match[1]}")
            elif match := re.fullmatch(r"Return\((.*)\)", text):
                steps.append(f"return {op(match[1])}")
            else:
                raise ValueError(text)
        return steps

    steps = body(0)
    assert cursor == len(rows) and iteration is not None

    return terms, variables, steps, iteration

def output(path):
    terms, variables, steps, loop = capture(path)
    out = [
        "-- SPDX-License-Identifier: Apache-2.0",
        "-- Generated by quote-map.py from the pinned optimized MIR capture.",
        "from RattleLanguage.Syntax use Body, Statement, Function, Ty,",
        "    acquire_release, add, addr, address_of, array, assign, atomic_load, atomic_store,",
        "    binary, bit_and, block, constant, copy, deref, div, element_of, eq, exit, field_of,",
        "    function, further, generic, ge, gt, intrinsic, int, load, loop, lt, map_pages, mul,",
        "    named_term, ne, non_null, not, operand, raw_pointer, rem, return, skip,",
        "    static_pointer, store, strict, sub, swap, thread_local_pointer, type_term, u8,",
        "    unary, usize, with_addr, wrapping, ◌⨾◌",
        "from std.List use List, [], ◌∷◌",
        "",
        "abbrev pub parameters : List Ty",
        "parameters = non_null ∷ usize ∷ usize ∷ usize ∷ []",
        "",
        "abbrev pub variables : List Ty",
        f"variables = {listing([ty(v) for v in pieces(variables)])}",
        "",
        "abbrev pub iteration_body : Body",
        f"iteration_body = {sequence(loop)}",
        "",
        "abbrev pub map_body : Body",
        f"map_body = {sequence(steps)}",
        "",
        "abbrev pub map_function : Function",
        "map_function = record {",
        "    generics = record { parameter_count = 0; terms =",
        "      " + " ∷\n      ".join([term(i) for i in pieces(terms)] + ["[] };"]),
        "    parameters = parameters; result = raw_pointer; variables = variables; body = map_body;",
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
        raise ValueError("the quoted map MIR differs from the pinned capture")
    else:
        print("quoted map MIR: passed")


if __name__ == "__main__":
    main()
