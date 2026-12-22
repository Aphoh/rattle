# SPDX-License-Identifier: Apache-2.0
"""Mount the pinned codec's unmodified canonical table proofs."""
import json
from pathlib import Path
import re
import sys

source = Path(sys.argv[1]).resolve()
rattle = source / "rattle"
dest = Path(sys.argv[2]).resolve()
stdlib = rattle / "antt" / "lib"


def write(path, data):
    # A focused proof workspace can share the original prepared files by hard link.
    temp = path.with_name(path.name + ".ownership-new")
    temp.write_text(data, encoding="utf-8")
    temp.replace(path)


def stage(directory, name, mounts, upstream, files, root):
    project = dest / directory
    target = project / "src"
    target.mkdir(parents=True, exist_ok=True)
    for file in files:
        write(target / file, (upstream / file).read_text(encoding="utf-8"))
    write(target / "Lib.antt", root)
    write(project / "antt-project.json", json.dumps({
        "name": name.replace(".", "_"),
        "mounts": {"std": str(stdlib), "native": str(stdlib / "native"), name: "."} | mounts,
        "native-extensions": ["nat"],
    }, indent=2) + "\n")


def fields(file, name, expected):
    source_text = file.read_text(encoding="utf-8")
    definition = re.search(rf"(?sm)^pub struct {name} \{{\n(.*?)^\}}", source_text)
    if definition is None:
        raise ValueError(f"unrecognized Rattle record {file.name}:{name}")
    actual = re.findall(r"(?m)^    pub ([a-z_]+): (.+),$", definition[1])
    if actual != expected:
        raise ValueError(f"unexpected Rattle fields in {file.name}:{name}: {actual!r}")


common = rattle / "examples/zlib/common"
inflate = rattle / "third_party/lean-zip/lean_inflate"
fields(common / "src/code.rt", "Code", [
    ("lengths", "[u8; 288]"), ("symbols", "usize"), ("used", "[u32; 16]"),
    ("first", "[u16; 17]"), ("sorted", "[u16; 288]"), ("words", "[u16; 288]"),
])
fields(inflate / "src/table.rt", "Entry", [("total", "u8"), ("before", "u8"), ("symbol", "u16")])
fields(inflate / "src/table.rt", "Table", [("code", "Code"), ("root", "[Entry; ROOT]"), ("subs", "[[Entry; SUB]; 288]")])
fields(inflate / "src/tables.rt", "Tables", [("main", "Table"), ("back", "Table")])

table_source = (inflate / "src/table.rt").read_text(encoding="utf-8")
for declaration in (
    "const ROOT_BITS: usize = 11;",
    "const ROOT: usize = 2048;",
    "const SUB: usize = 16;",
    "const NOTHING: u16 = 511;",
    "const LINK: u16 = 512;",
):
    if table_source.count(declaration) != 1:
        raise ValueError(f"unexpected codec table layout constant: {declaration}")

stage("common-code-types", "Rattle.common.types", {}, common, [], """-- Logical projection used by the pinned AnTT specifications. The linked proof
-- separately relates each projected array member to its native memory slot.
from Prim.Native.Nat use ℕ
from std.List use List

pub record code-Code : Type 0 where
    pub lengths : List ℕ
    pub symbols : ℕ
    pub used : List ℕ
    pub first : List ℕ
    pub sorted : List ℕ
    pub words : List ℕ
""")

stage("lean-inflate-types", "Rattle.lean_inflate.types", {
    "Rattle.common.types": "../common-code-types",
}, inflate, [], """-- Logical projections of the Rattle fields checked by the pinned specifications.
from Prim.Native.Nat use ℕ
from Rattle.common.types use code-Code
from std.List use List

pub record table-Entry : Type 0 where
    pub total : ℕ
    pub before : ℕ
    pub symbol : ℕ

pub record table-Table : Type 0 where
    pub code : code-Code
    pub root : List table-Entry
    pub subs : List (List table-Entry)

pub record tables-Tables : Type 0 where
    pub main : table-Table
    pub back : table-Table
""")

stage("common-runs", "Rattle.common.specs", {
    "Rattle.common.types": "../common-code-types",
    "Rattle.lemmas.specs": "../lemmas",
    "Rattle.format.specs": "../format",
}, common / "specs", ["Runs.antt", "Codes.antt"], "pub mod Runs\npub mod Codes\npub mod Lemmas\n")
stream = dest / "common-runs/src"
(stream / "Lemmas").mkdir(exist_ok=True)
write(stream / "Lemmas.antt", "pub mod Stream\n")
write(stream / "Lemmas/Stream.antt", (common / "specs/Lemmas/Stream.antt").read_text(encoding="utf-8"))
mounts = {
    "Rattle.common.specs": "../common-runs",
    "Rattle.common.types": "../common-code-types",
    "Rattle.lean_inflate.types": "../lean-inflate-types",
    "Rattle.format.specs": "../format",
    "Rattle.lemmas.specs": "../lemmas",
}
stage("lean-inflate-entries", "Rattle.lean_inflate.specs", mounts,
      inflate / "specs", ["Entries.antt"], "pub mod Entries\n")
stage("lean-inflate-table", "Rattle.lean_inflate.proofs.Lemmas",
      mounts | {"Rattle.lean_inflate.specs": "../lean-inflate-entries"},
      inflate / "proofs/Lemmas", ["Table.antt"], "pub mod Table\n")

# The generated core's default tactic is only re-exported here. Leave the
# upstream invariant and every theorem unchanged, omitting that unused export
# and its compiler-generated dependency from this replay-only mount.
table_lemmas = dest / "lean-inflate-table" / "src" / "Table.antt"
text = table_lemmas.read_text(encoding="utf-8")
for unused in (
    "from Rattle.lemmas.specs.Ops use ops\n",
    "pub ruleset table-default_tactic = (ops, All-get_or, pow_mono)\n",
):
    if text.count(unused) != 1:
        raise ValueError(f"unexpected upstream tactic declaration: {unused.rstrip()}")
    text = text.replace(unused, "")
write(table_lemmas, text)
