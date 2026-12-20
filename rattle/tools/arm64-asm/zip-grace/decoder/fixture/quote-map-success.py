"""Extract the exact successful rt_f5 continuation and its enclosing suffixes."""
import hashlib
from pathlib import Path
import sys

HASH = "7f39409ed49b3e6dd4ae67f1216c7055c7ad978da76856ca9576e68e9410bcf8"


def emit(name, body):
    lines = ["abbrev pub " + name + " : Body", name + " ="]
    lines.extend("    " + row.strip() for row in body.splitlines())
    if body.splitlines()[-1].strip() != "skip":
        lines.append("    skip")
    return "\n".join(lines)


def main(path):
    raw = path.read_bytes()
    assert hashlib.sha256(raw).hexdigest() == HASH
    text = raw.decode()
    # Markers occur in the first request's branch in the frozen quotation.
    assert text.count("assign 67 (intrinsic map_pages") == 1
    stage = text.split("assign 67 (intrinsic map_pages", 1)[1]
    post, outer = stage.split("\n) ⨾\n    assign 52 (operand (constant raw_pointer 0))", 1)
    post = post.split("\n    assign 68 ", 1)[1]
    post = "assign 68 " + post.strip()
    outer = "assign 52 (operand (constant raw_pointer 0))" + outer
    rest_of_inner, retry = outer.split("\n) ⨾\n    return (copy 52) ⨾", 1)
    rest_of_inner = rest_of_inner.removesuffix("\n) ⨾\n    skip")
    after_return = retry.split("\n) ⨾\n    Statement.call 83 ", 1)[1]
    after_return = "Statement.call 83 " + after_return.rsplit("\n)\n", 1)[0]
    assert after_return.endswith("skip")
    after_take, sizing = post.split("\n    assign 70 ", 1)
    sizing = "assign 70 " + sizing
    before_pointers, pointers = sizing.split("\n    assign 79 ", 1)
    suffix = "assign 53 " + pointers.split("\n    assign 53 ", 1)[1]
    print("""-- SPDX-License-Identifier: Apache-2.0
-- Generated from the frozen optimized rt_f5 quotation.
from RattleLanguage.Syntax use Body, Statement, acquire_release, add, addr, address_of,
    assign, binary, bit_and, block, constant, copy, deref, eq, exit, field_of, function,
    further, generic, gt, int, intrinsic, load, lt, map_pages, ne, operand, raw_pointer, rem,
    return, skip, static_pointer, store, strict, sub, swap, thread_local_pointer, u8, usize,
    with_addr, ◌⨾◌
from std.List use [], ◌∷◌
""")
    for name, fragment in [
        ("success_body", post),
        ("nonnull_guard", after_take.strip()),
        ("sizing_body", before_pointers.strip()),
        ("success_exit", suffix.strip()),
        ("failure_after_guard", rest_of_inner.strip()),
        ("retry_body", after_return.strip()),
    ]:
        print(emit(name, fragment), "\n", sep="")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
