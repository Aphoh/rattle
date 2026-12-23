"""Quote the complete linked ELF as exact eight-bit bytes for the x86 model."""
import hashlib
import json
from pathlib import Path
import sys

file = Path("cat")
data = file.read_bytes()
digest = hashlib.sha256(data).hexdigest()
size = len(data)
blocks = [(offset, int.from_bytes(data[offset:offset + 128], "little"))
          for offset in range(0, size, 128)]

def lookup(items, indent=2):
    if len(items) == 1:
        return " " * indent + hex(items[0][1])
    half = len(items) // 2
    left, right = items[:half], items[half:]
    pad = " " * indent
    return (pad + f"cond (ltb offset {right[0][0]:#x})\n"
            + pad + "(\n" + lookup(left, indent + 2) + "\n" + pad + ")\n"
            + pad + "(\n" + lookup(right, indent + 2) + "\n" + pad + ")")

source = f"""-- SPDX-License-Identifier: Apache-2.0
-- Exact frozen x86 cat ELF bytes (SHA-256 {digest}).
from Prim.Native.Nat use ℕ, ◌%◌, ◌/◌, ◌^◌
from X86.Base.Bits use Bits
from X86.Init use ◌#◌
from X86User.Abi.Elf use File
from native.Bool use ltb
from std.Bool use cond

unfoldable pub packed_at : ℕ → ℕ
packed_at offset =
  cond (ltb offset {size:#x})
    (
{lookup(blocks, 6)}
    )
    0

unfoldable pub raw_byte : ℕ → Bits 8
raw_byte offset = (packed_at offset / (256 ^ (offset % 128))) # 8

unfoldable pub file : File
file = record {{ size = {size:#x}; byte = raw_byte }}
"""
Path("src/Packed.antt").write_text(source)
config = json.loads(Path(sys.argv[1]).read_text())
config["name"] = "X86CatVerdictBytes"
Path("antt-project.json").write_text(json.dumps(config, indent=2) + "\n")
