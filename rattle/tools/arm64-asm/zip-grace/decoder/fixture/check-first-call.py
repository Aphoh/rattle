# SPDX-License-Identifier: Apache-2.0
"""Check the lean-zip first-call bridge against the retained compiler capture."""
import csv
import gzip
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys

if len(sys.argv) != 3:
    sys.exit(f"Usage: {sys.argv[0]} PR30_SOURCE_DIRECTORY DECOMPRESS_ELF")
source, binary = map(Path, sys.argv[1:])
fixture = Path(__file__).resolve().parent
sys.path.insert(0, str(source / "rattle/tools/arm64-asm/verify"))
from elf import load_elf

elf = binary.read_bytes()
digest = hashlib.sha256(elf).hexdigest()
assert digest == "3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866"
image = load_elf(elf)
main, call, target = 0x410DD0, 0x410E34, 0x412E64
words = image.words(main, call + 4 - main)
assert len(words) == 26
assert image.words(target, 4) == (words[0],)
word = words[-1]
assert word >> 26 == 0b100101
offset = (word & ((1 << 26) - 1)) << 2
if offset >= 1 << 27:
    offset -= 1 << 28
assert call + offset == target

with (fixture / "function-map.tsv").open() as source:
    by_symbol = {line[2]: line for line in csv.reader(source, delimiter="\t")}
main_row, take_row = by_symbol["rt_f0"], by_symbol["rt_f2"]
assert (int(main_row[0], 16), main_row[4]) == (main, "decompress::main")
assert (int(take_row[0], 16), take_row[4]) == (target, "heap::alloc::kept::take")

with gzip.open(fixture / "decompress.mir.gz", "rt", encoding="utf-8") as capture:
    mir = capture.read()
main_mir = mir.split("after rt_f0 ", 1)[1].split("\nafter ", 1)[0]
first_call = next(line for line in main_mir.splitlines() if re.match(r"\d+ Call\(", line))
match = re.fullmatch(
    r"7 Call\((\d+), Function\(ItemId \{ hash: (\d+) \}, \[\]\), \[(.*)\]\)", first_call
)
assert match is not None
dest, item, operands = match.groups()
operands = [int(n) for n in re.findall(r"Constant\(Usize, (\d+)\)", operands)]
assert (int(dest), int(item), operands) == (4, int(take_row[3], 16), [524288, 524288, 1])
static_mir = re.search(r"5 Assign\(3, StaticPointer\(ItemId \{ hash: (\d+) \}\)\)", main_mir)
assert static_mir is not None
static_id = int(static_mir.group(1))
symbols = subprocess.check_output(
    ["aarch64-linux-gnu-nm", "--print-size", "--defined-only", binary], text=True
).splitlines()
static_symbol = f"__rt_{static_id:016x}"
static_row = next(line.split() for line in symbols if line.split()[-1] == static_symbol)
assert (int(static_row[0], 16), int(static_row[1], 16)) == (0x4600B0, 1)

actual = {
    "elf_sha256": digest,
    "main_pc": hex(main),
    "main_item_id": "0x" + main_row[3],
    "bl_pc": hex(call),
    "callee_pc": hex(target),
    "callee_item_id": "0x" + take_row[3],
    "return_pc": hex(call + 4),
    "mir_dest": int(dest),
    "mir_usize_operands": operands,
    "static_id": hex(static_id),
    "static_symbol": static_symbol,
    "static_addr": "0x" + static_row[0].lstrip("0"),
    "code_words": [f"0x{word:08x}" for word in words],
}
assert actual == json.loads((fixture / "main-first-call.json").read_text())
print(f"First main call {call:#x} -> {target:#x}: pinned ELF, symbol and optimized MIR matched")
