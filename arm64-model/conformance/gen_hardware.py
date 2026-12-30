# SPDX-License-Identifier: Apache-2.0
"""Writes AnTT tests from recordings of real AArch64 processors.

    python3 gen_hardware.py hardware ../antt/AArch64/Conformance

`cases.tsv` has one instruction in each row. `crosscheck.txt` has 32 functions with 32 calls each.
hardware/README.md says where they come from.
"""
import pathlib
import sys

SPDX = "-- SPDX-License-Identifier: Apache-2.0\n"
# The recordings are the work of others. arm64-model/NOTICE names them.
CASES_HEAD = (SPDX +
              "-- Written by arm64-model/conformance/gen_hardware.py from hardware/cases.tsv (arm64-model/NOTICE).\n")
CALLS_HEAD = ("-- Copyright 2026 Ethan (ethaenall) and contributors\n" + SPDX +
              "-- Modified from A64 Crosscheck: arm64-model/conformance/gen_hardware.py wrote it from\n"
              "-- hardware/crosscheck.txt (arm64-model/NOTICE).\n")
UNFOLD = "unfolding AArch64.Unfold.all\n"


def bits(n, size=64):
    return f"{n:#x} # {size}"


def listed(items, indent="    "):
    lines, line = [], indent + "["
    for i, item in enumerate(items):
        piece = " " + item + ("," if i + 1 < len(items) else " ]")
        if len(line) + len(piece) > 100:
            lines.append(line)
            line = indent + " "
        line += piece
    return "\n".join(lines + [line]) if items else indent + "[]"


def pstate(n):
    named = zip("nzcv", (8, 4, 2, 1))
    return "(record { " + "; ".join(f"{k} = {'true' if n & b else 'false'}" for k, b in named) + " })"


def read_state(text):
    fields = dict(item.split("=") for item in text.split())
    regs = [int(fields.pop(f"x{i}", "0"), 16) for i in range(31)]
    out = regs, int(fields.pop("sp", "300000001080"), 16), int(fields.pop("pc"), 16), int(fields.pop("nzcv"), 16)
    assert not fields, fields
    return out


def read_memory(text):
    if text == "-":
        return []
    data = bytes.fromhex(text.split(":")[-1])
    assert len(data) == 256
    return [int.from_bytes(data[i:i + 8], "little") for i in range(0, 256, 8)]


def cases(text):
    out = [CASES_HEAD + """-- One instruction runs from the recorded state. The test compares SP, PC, the flags, the status, X0 to
-- X30, and the 256 bytes of the data.
use AArch64.Conformance.Recorded.{all_registers, memory, observed, read_words, run, state}
use X86.Init.{[], false, refl, true, ◌#◌, ◌++◌, ◌∷◌, ◌≡◌}
"""]
    for row in text.splitlines():
        name, _, _, asm, word, before, mem_in, after, mem_out, end = row.split("\t")
        assert end == "ok"
        name = name.replace("-", "_")
        regs, sp, pc, flags = read_state(before)
        regs1, sp1, pc1, flags1 = read_state(after)
        base = 0 if mem_in == "-" else int(mem_in.split(":")[0], 16)
        data, data1 = read_memory(mem_in), read_memory(mem_out)
        assert len(data) == len(data1)
        want = [sp1, pc1, flags1, 0] + regs1 + data1
        out.append(f"""
-- {asm}
{name} :
  (let s =
    run 1 (
      state
{listed([bits(r) for r in regs], ' ' * 8)}
        ({bits(sp)}) ({bits(pc)}) {pstate(flags)}
        (memory ({bits(pc)}) (4 # 64) [ {bits(int(word, 16))} ] ({bits(base)}) ({bits(8 * len(data))})
{listed([bits(d) for d in data], ' ' * 10)})) in
    observed s all_registers ++ read_words s.mem ({bits(base)}) {len(data)})
  ≡
{listed([bits(w) for w in want])}
{UNFOLD}{name} = refl
""")
    return "".join(out)


def functions(text):
    out = [CALLS_HEAD + """-- A test makes 8 of the 32 recorded calls of one function: each fourth one. A call runs from the first instruction to
-- the return. The test compares X0 and the flags, and `returned` compares X1, X29, X30, SP and PC.
use AArch64.Conformance.Recorded.{returned}
use X86.Init.{false, refl, true, ◌#◌, ◌∷◌, ◌≡◌, []}
"""]
    for at, block in enumerate(text.strip().split("\n\n")):
        first, *rows = block.splitlines()
        words = [int(w, 16) for w in first.split()]
        words += [0] * (len(words) % 2)
        code = [bits(a | b << 32) for a, b in zip(words[::2], words[1::2])]
        calls, want = [], []
        for row in rows[::4]:
            x0, x1, flags, x0_1, flags_1, steps = (int(v, 16) for v in row.split())
            calls.append(f"({bits(x0)}, {bits(x1)}, {pstate(flags)[1:-1]}, {steps})")
            want.append(f"({bits(x0_1)}, {bits(flags_1)})")
        out.append(f"""
function_{at:02} :
  returned
{listed(code)}
{listed(calls)}
  ≡
{listed(want)}
{UNFOLD}function_{at:02} = refl
""")
    return "".join(out)


source, target = map(pathlib.Path, sys.argv[1:])
(target / "HardwareCases.antt").write_text(cases((source / "cases.tsv").read_text()))
(target / "HardwareCalls.antt").write_text(functions((source / "crosscheck.txt").read_text()))
