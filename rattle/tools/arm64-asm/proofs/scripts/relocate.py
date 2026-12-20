#!/usr/bin/env python3
"""Move the code addresses that proofs name from one build of an ELF to another.

Each instruction of the old .text is matched to an instruction of the new one when both
disassemble the same, with branch targets written relative to the instruction. Literals
(`0x4.....`) that name a matched instruction, or the end of a matched run, are rewritten, as
are file offsets of .text (`0x1....`, the address less 0x400000). With `--entry OLD:NEW`,
`wordAt K`, `arith_entry + 4 * K` and `K has_words` (the K-th
word from that entry) move too. Any other literal inside .text is
reported and left alone.

usage: relocate.py OLD.elf NEW.elf [--write] [--entry OLD:NEW] FILE...
"""
import difflib, re, subprocess, sys

OBJDUMP = "aarch64-linux-gnu-objdump"

def text(elf):
    out = subprocess.run([OBJDUMP, "-d", "--no-show-raw-insn", "-j", ".text", elf],
                         capture_output=True, text=True, check=True).stdout
    rows = []
    for line in out.splitlines():
        m = re.match(r"\s+([0-9a-f]+):\s+(.*)$", line)
        if not m:
            continue
        a = int(m.group(1), 16)
        ins = re.sub(r"\s*//.*$", "", m.group(2)).strip()
        ins = re.sub(r"\b([0-9a-f]{6}) <[^>]*>",
                     lambda t: "pc%+d" % (int(t.group(1), 16) - a), ins)
        rows.append((a, ins))
    return rows

def symbols(elf):
    out = subprocess.run(["nm", "-n", elf], capture_output=True, text=True, check=True).stdout
    starts = {}
    for line in out.splitlines():
        parts = line.split()
        if len(parts) == 3 and parts[1] in "Tt" and not parts[2].startswith("$"):
            starts.setdefault(int(parts[0], 16), parts[2])
    return starts

def owner(starts, a):
    best = None
    for s in starts:
        if s <= a and (best is None or s > best):
            best = s
    return starts.get(best)

def mapping(old, new, old_syms, new_syms):
    """Instructions match only inside functions of the same name, and a function's entry only
    another's entry."""
    sm = difflib.SequenceMatcher(None, [i for _, i in old], [i for _, i in new], autojunk=False)
    at = {}
    def keep(a, b):
        if owner(old_syms, a) != owner(new_syms, b):
            return False
        return (a in old_syms) == (b in new_syms)
    for i, j, n in sm.get_matching_blocks():
        for k in range(n):
            a, b = old[i + k][0], new[j + k][0]
            if keep(a, b):
                at[a] = b
        if n:
            a, b = old[i + n - 1][0], new[j + n - 1][0]
            if keep(a, b) and owner(old_syms, a + 4) == owner(old_syms, a):
                at.setdefault(a + 4, b + 4)
    return at

def main():
    args = sys.argv[1:]
    write = "--write" in args
    args = [a for a in args if a != "--write"]
    entry = None
    if "--entry" in args:
        i = args.index("--entry")
        entry = tuple(int(x, 0) for x in args[i + 1].split(":"))
        del args[i:i + 2]
    old, new = text(args[0]), text(args[1])
    lo, hi = old[0][0], old[-1][0] + 4
    at = mapping(old, new, symbols(args[0]), symbols(args[1]))
    bad = 0
    for path in args[2:]:
        src = open(path).read()
        def miss(m, a):
            nonlocal bad
            bad += 1
            line = src.count("\n", 0, m.start()) + 1
            print("%s:%d: 0x%x is in .text but no matched instruction starts there" % (path, line, a))
            return m.group(0)
        def sub(m):
            a = int(m.group(0), 16)
            base = 0x400000 if m.group(0).startswith("0x1") else 0
            if not (lo <= a + base <= hi):
                return m.group(0)
            if a + base in at:
                return "0x%x" % (at[a + base] - base)
            return miss(m, a + base)
        def sub_word(m):
            a = entry[0] + 4 * int(m.group(2))
            if a not in at:
                return miss(m, a)
            return "%s%d" % (m.group(1), (at[a] - entry[1]) // 4)
        out = re.sub(r"\b0x(?:4[0-9a-f]{5}|1[0-9a-f]{4})\b", sub, src)
        if entry:
            out = re.sub(r"\b(wordAt |arith_entry \+ 4 \* )(\d+)\b", sub_word, out)
            out = re.sub(r"\b()(\d+)(?= has_words\b)", sub_word, out)
        if out != src:
            print("%s: %d line(s) changed" % (path, sum(1 for x, y in zip(src.splitlines(), out.splitlines()) if x != y)))
            if write:
                open(path, "w").write(out)
    print("unmatched: %d" % bad)
    return 1 if bad else 0

sys.exit(main())
