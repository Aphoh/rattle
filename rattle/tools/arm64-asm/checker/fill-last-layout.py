#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Instantiate the rt_f14 proof for the slow symbols call in a replay tree.

AnTT's symbolic instruction execution needs concrete offsets and PCs.
The caller words, frame bounds, and return PC vary.
The generated source is checked against the same packed ELF as the baseline.
"""
from dataclasses import dataclass
from pathlib import Path
import argparse
import re


@dataclass(frozen=True)
class Layout:
    reader: int
    link: int

    @property
    def output(self):
        return self.reader + 24


HEADER = Layout(248, 0x418e34)
SYMBOLS = Layout(160, 0x41e678)
FRAME = 304
MODULES = {
    "ShortRefillRepeat": "SymbolsRefillRepeat",
    "FillLastSetup": "SymbolsFillLastSetup",
    "FillLastInit": "SymbolsFillLastInit",
    "FillLastReturn": "SymbolsFillLastReturn",
    "FillLastFull": "SymbolsFillLastFull",
}


def offsets(source, old, new, fields):
    """Shift only integer tokens in the selected part of a proof."""
    values = {str(old + i): str(new + i) for i in fields}
    missing = set(values) - set(re.findall(r"\b[0-9]+\b", source))
    if missing:
        raise ValueError(f"missing layout tokens {sorted(missing)}")
    return re.sub(r"\b[0-9]+\b", lambda m: values.get(m[0], m[0]), source)


def specialize(name, source, layout):
    old, new = HEADER.reader, layout.reader
    out, dest = HEADER.output, layout.output
    if name == "ShortRefillRepeat":
        head, caller = source.split("pub record ShortCallerFrame ")
        caller = offsets(caller, old, new, (0, 8, 16, 24))
        source = head + "pub record ShortCallerFrame " + caller
        source = offsets(source, FRAME + old, FRAME + new, (0, 8, 16, 24))
    elif name == "FillLastSetup":
        source = offsets(source, FRAME + old, FRAME + new, (16,))
    elif name == "FillLastInit":
        # Reuse the original result type consumed by fill_last_taken.
        before, rest = source.split("pub record Initialized ")
        _, after = rest.split("mod _ (s : LinuxState)")
        source = (before.replace("pub record LastInput",
                  "from ZipGraceChecksumBlock.FillLastInit use Initialized\n\npub record LastInput")
                  + "mod _ (s : LinuxState)" + after)
        source = offsets(source, old, new, (0, 8, 16))
        # The independent save of x19 remains at callee SP + 272.
        source = source.replace(f"off + 8 ≤ {out} →", f"off + 8 ≤ {dest} →")
    elif name == "FillLastReturn":
        source = offsets(source, FRAME + out, FRAME + dest, (0, 8, 16, 24))
    elif name == "FillLastFull":
        # Keep the original definition of padding. Avoid adjusting the local
        # x19, x20, x29 and x30 save slots in the proof body.
        before, rest = source.split("abbrev pub padded ")
        _, records = rest.split("pub record Call ")
        records, proof = records.split("pub fill_last :")
        records = offsets(records, out, dest, (0, 8, 16, 24))
        proof = offsets(proof, FRAME + out, FRAME + dest, (0, 24, 25))
        proof = proof.replace(f"small : i < {out + 25}", f"small : i < {dest + 25}")
        for i in (0, 8, 16):
            proof = proof.replace(f"address {out + i} omega", f"address {dest + i} omega")
        source = (before.replace("first short-reader", "first slow symbols")
                  .replace("from std.Bool use cond, true", "from std.Bool use true")
                  + "from ZipGraceChecksumBlock.FillLastFull use padded\n\n"
                  + "pub record Call " + records + "pub fill_last :" + proof)
    else:
        raise ValueError(name)
    if name in ("FillLastReturn", "FillLastFull"):
        old_pc = hex(HEADER.link)
        if old_pc not in source:
            raise ValueError(f"missing continuation in {name}")
        source = source.replace(old_pc, hex(layout.link))
    for old_name, new_name in MODULES.items():
        if old_name != name:
            source = source.replace("ZipGraceChecksumBlock." + old_name + " use",
                                    "ZipGraceChecksumBlock." + new_name + " use")
    return source


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("src", type=Path, help="temporary checker project src directory")
    args = parser.parse_args()
    for template, generated in MODULES.items():
        source = (args.src / (template + ".antt")).read_text()
        result = specialize(template, source, SYMBOLS)
        path = args.src / (generated + ".antt")
        # A replay tree may use hard links to the original proof files.
        temporary = path.with_suffix(".antt.new")
        temporary.write_text(result)
        temporary.replace(path)


if __name__ == "__main__":
    main()
