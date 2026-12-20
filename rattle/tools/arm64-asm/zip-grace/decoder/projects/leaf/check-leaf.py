#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Check the hand quotation of rt_f75 against the pinned MIR capture and symbol map."""
import argparse
import gzip
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parent
SYMBOL = "rt_f75"
ITEM = "0163ff3edd57bff1"
NAME = "core::ops::Drop::drops_nothing"
HEADER = (
    f"after {SYMBOL} {ITEM} {NAME} "
    "[Concrete { index: 164 }, Concrete { index: 167 }] "
    "Function { generics: Generics { parameter_count: 2, terms: [] }, "
    "parameters: [], result: Bool, variables: [Bool, NonNull, NonNull, Usize, Int(U32), "
    "Unit, RawPointer, NonNull, NonNull], entry: Start, body: .. }"
)
BODY = ["0 Assign(0, Operand(Constant(Bool, 0)))", "0 Return(Copy(0))"]


def check(directory):
    with gzip.open(directory / "decompress.mir.gz", "rt", encoding="utf-8") as stream:
        lines = stream.read().splitlines()
    entries = [i for i, line in enumerate(lines) if line.startswith(f"after {SYMBOL} ")]
    if len(entries) != 1:
        raise ValueError(f"{SYMBOL} appears {len(entries)} times in optimized MIR")
    start = entries[0]
    end = start + len(BODY) + 1
    if lines[start:end] != [HEADER, *BODY] or (end < len(lines) and re.match(r"^\d+ ", lines[end])):
        raise ValueError(f"{SYMBOL} capture differs from the quoted function")
    rows = (directory / "function-map.tsv").read_text().splitlines()
    expected = f"0x435858\t56\t{SYMBOL}\t{ITEM}\t{NAME}"
    if [line for line in rows if f"\t{SYMBOL}\t" in line] != [expected]:
        raise ValueError(f"linked symbol map differs from {expected}")
    mir = " ".join((ROOT / "src" / "Mir.antt").read_text().split())
    quote = (
        "function = record { generics = record { parameter_count = 2; terms = [] }; "
        "parameters = []; result = bool; variables = bool ∷ non_null ∷ non_null ∷ usize ∷ "
        "int u32 ∷ unit ∷ raw_pointer ∷ non_null ∷ non_null ∷ []; "
        "body = assign 0 (operand (constant bool 0)) ⨾ return (copy 0) ⨾ skip }"
    )
    if quote not in mir:
        raise ValueError("Mir.antt quotation differs from the checked MIR")
    print(f"{SYMBOL} {NAME} 0x435858..0x435890 {BODY}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("fixture", type=Path)
    try:
        check(parser.parse_args().fixture)
    except (OSError, ValueError) as error:
        sys.exit(f"check-leaf: {error}")
