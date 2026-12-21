# SPDX-License-Identifier: Apache-2.0
"""Mount the upstream checksum and bit-reader invariants."""
import json
from pathlib import Path
import re
import shutil
import sys

source, dest = (Path(arg).resolve() for arg in sys.argv[1:])
stdlib = source / "rattle" / "antt" / "lib"
rattle = source / "rattle"
common = {"std": str(stdlib), "native": str(stdlib / "native")}


def project(directory, name, mounts, upstream, files, root=None):
    target = dest / directory
    src = target / "src"
    src.mkdir(parents=True, exist_ok=True)
    for file in files:
        file_target = src / file
        file_target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(upstream / file, file_target)
    if root is not None:
        (src / "Lib.antt").write_text(root, encoding="utf-8")
    (target / "antt-project.json").write_text(
        json.dumps({"name": name.replace(".", "_"), "mounts": common | {name: "."} | mounts, "native-extensions": ["nat"]}, indent=2)
        + "\n",
        encoding="utf-8",
    )


format_root = rattle / "examples/zlib/format"
tables = (format_root / "src/tables.rt").read_text(encoding="utf-8")
table_source = ["from Prim.Native.Nat use ℕ", "from std.List use List, [], ◌∷◌", ""]
for name in ("LENGTH_BASES", "LENGTH_EXTRAS", "DISTANCE_BASES", "DISTANCE_EXTRAS", "LENGTH_CODE_ORDER"):
    declaration = re.search(rf"(?m)^pub static {name}: \[usize; (\d+)\] = \[([\s\d,]+)\];$", tables)
    if declaration is None:
        raise ValueError(f"unrecognized Rattle table declaration {name}")
    values = [int(value) for value in declaration[2].split(",") if value.strip()]
    if len(values) != int(declaration[1]):
        raise ValueError(f"wrong Rattle table length for {name}")
    table_source.extend((f"unfoldable pub tables-{name} : List ℕ",
                         f"tables-{name} = {' ∷ '.join(map(str, values))} ∷ []", ""))
project("format-types", "Rattle.format.types", {}, format_root, [], "\n".join(table_source))
format_files = ["Adler32", "Parser", "Bits", "Bytes", "Deflate", "Huffman", "Tables", "Zlib"]
project(
    "format", "Rattle.format.specs", {"Rattle.format.types": "../format-types"}, format_root / "specs",
    [name + ".antt" for name in format_files], "".join(f"pub mod {name}\n" for name in format_files),
)
format_mount = {"Rattle.format.specs": "../format"}
project(
    "common-runs", "Rattle.common.specs", {}, rattle / "examples/zlib/common/specs", ["Runs.antt"],
    "pub mod Runs\n",
)
project(
    "checksum", "Rattle.checksum.specs", format_mount,
    rattle / "third_party/adler2/checksum/specs", ["Lib.antt", "Labels.antt"],
)
lemma_modules = ["Base", "Buffer", "Num", "BitLaws", "LittleEndian", "Chained", "Words",
                 "Stored", "Readers", "HuffmanLaws", "Paste", "Turn", "Counts", "Limits", "Look", "TableLaws", "Same", "SameFrames", "Monad", "Kraft",
                 "Fuel", "HeaderLaws", "Steps", "Header"]
chained = ["Bits", "Deflate", "Huffman", "Frames"]
project(
    "lemmas", "Rattle.lemmas.specs", format_mount | {"Rattle.format.types": "../format-types"}, rattle / "examples/zlib/lemmas/specs",
    [name + ".antt" for name in lemma_modules if name != "Chained"]
    + ["Base/Bitwise.antt", "Base/Lists.antt", "Base/Numbers.antt", "Base/Tests.antt"]
    + [f"Chained/{name}.antt" for name in chained],
    "".join(f"pub mod {name}\n" for name in lemma_modules),
)

# The generated format types replace the upstream Rattle table projections.
# Open those concrete lists for the unchanged finite comparisons.
table_laws = dest / "lemmas/src/TableLaws.antt"
laws = table_laws.read_text(encoding="utf-8")
for kind in ("length", "distance"):
    unfolding = f"unfolding {kind}_base {kind}_extra"
    if laws.count(unfolding) != 1:
        raise ValueError(f"unrecognized upstream table unfolding for {kind}")
    laws = laws.replace(
        unfolding,
        f"{unfolding} Rattle.format.types.tables-{kind.upper()}_BASES Rattle.format.types.tables-{kind.upper()}_EXTRAS",
    )
table_laws.write_text(laws, encoding="utf-8")

# The pinned header proof's ORDER is exposed by the generated format types.
header = dest / "lemmas/src/Header.antt"
header_source = header.read_text(encoding="utf-8")
unfolding = "unfolding length_code\nlength_code-snoc"
if header_source.count(unfolding) != 1:
    raise ValueError("unrecognized upstream length_code unfolding")
header.write_text(header_source.replace(
    unfolding, "unfolding length_code Rattle.format.types.tables-LENGTH_CODE_ORDER\nlength_code-snoc"
), encoding="utf-8")

(dest / "lemmas/src/Chained.antt").write_text("".join(f"pub mod {name}\n" for name in chained), encoding="utf-8")
project(
    "proofs", "Rattle.checksum.crate.proofs",
    format_mount | {"Rattle.checksum.specs": "../checksum", "Rattle.lemmas.specs": "../lemmas"},
    rattle / "third_party/adler2/checksum/proofs", ["Sums.antt"], "pub mod Sums\n",
)

project(
    "inflate-header", "Rattle.inflate.proofs.Lemmas",
    format_mount | {"Rattle.common.specs": "../common-runs", "Rattle.lemmas.specs": "../lemmas"},
    rattle / "examples/zlib/inflate/proofs/Lemmas", ["Header.antt"], "pub mod Header\n",
)
