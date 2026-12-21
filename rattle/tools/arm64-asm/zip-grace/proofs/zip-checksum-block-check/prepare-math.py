# SPDX-License-Identifier: Apache-2.0
"""Mount the upstream checksum and bit-reader invariants."""
import json
from pathlib import Path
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


project(
    "format", "Rattle.format.specs", {},
    rattle / "examples/zlib/format/specs", ["Adler32.antt", "Parser.antt", "Bits.antt", "Bytes.antt"],
    "pub mod Adler32\npub mod Parser\npub mod Bits\npub mod Bytes\n",
)
format_mount = {"Rattle.format.specs": "../format"}
project(
    "checksum", "Rattle.checksum.specs", format_mount,
    rattle / "third_party/adler2/checksum/specs", ["Lib.antt", "Labels.antt"],
)
project(
    "lemmas", "Rattle.lemmas.specs", format_mount, rattle / "examples/zlib/lemmas/specs",
    ["Base.antt", "Base/Bitwise.antt", "Base/Lists.antt", "Base/Numbers.antt", "Base/Tests.antt",
     "Buffer.antt", "Num.antt", "BitLaws.antt", "LittleEndian.antt", "Chained/Bits.antt", "Words.antt"],
    "pub mod Base\npub mod Buffer\npub mod Num\npub mod BitLaws\npub mod LittleEndian\npub mod Chained\npub mod Words\n",
)
(dest / "lemmas/src/Chained.antt").write_text("pub mod Bits\n", encoding="utf-8")
project(
    "proofs", "Rattle.checksum.crate.proofs",
    format_mount | {"Rattle.checksum.specs": "../checksum", "Rattle.lemmas.specs": "../lemmas"},
    rattle / "third_party/adler2/checksum/proofs", ["Sums.antt"], "pub mod Sums\n",
)
