#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Check the optimizer's structural witness and render the pre-optimization MIR."""
import gzip
import hashlib
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent


def require(condition, message):
    if not condition:
        raise ValueError(message)


def verified(path, digest):
    data = path.read_bytes()
    if path.suffix == ".gz":
        data = gzip.decompress(data)
    require(hashlib.sha256(data).hexdigest() == digest, f"wrong hash for {path.name}")
    return data


def tables(terms):
    items, units = {}, []
    for key, body in (line.split(" = ", 1) for line in terms.decode().splitlines() if " = " in line):
        if not key.endswith('.code"'):
            require(key not in items, "duplicate quotation key")
            items[key] = body
            continue
        functions = {}
        for tag, name in re.findall(r'record \{0 = (\d+); 1 = ("Quoted-\d+\.function-\d+")\}', body):
            require(int(tag) not in functions, "duplicate function id")
            functions[int(tag)] = items.pop(name)
        declarations = [(tag, items.pop(name)) for tag, name in
                        re.findall(r'(?:record \{0 = (\d+); 1 = )?("Quoted-\d+\.declaration-\d+")', body)]
        units.append((functions, declarations))
    require(not items, "unaccounted MIR item")
    return units


def check(source, witness, mentioned, complete):
    (before, decls), = tables(source)
    (reads, needed), (changed, extra), (exposed, other) = tables(witness)
    (first, first_decls), (kept, last_decls) = tables(complete)
    require(len(before) == 603 and len(reads) == 581 and reads.items() <= before.items(), "read mismatch")
    require(len(mentioned) == 1 and set(mentioned) <= before.keys(), "missing reference")
    require(len(decls) == 2007 and decls == needed == last_decls, "declaration mismatch")
    require(not (extra or other or exposed or first_decls), "unexpected declaration or exposure")
    require(len(changed) == 635 and list(first.items()) == list(changed.items()), "changed rows differ")
    require(len(changed.keys() - before.keys()) == 189, "wrong new id count")
    require(len(kept) == 157 and list(kept.items()) ==
            [(k, v) for k, v in before.items() if k not in changed], "retained rows differ")
    print("603 original = 446 replaced + 157 retained. 635 changed = 446 replacements + 189 fresh.")
    print("581 source reads, 1 mention, 2007 declarations, 0 exposures. Both result units agree.")


def prepare(root):
    source = verified(HERE / "source.terms.gz", "ea9c4b3f3bbfe224a78b25715f50006b3a9cb8f4630f9c1cf78cf7f8e8a6e202")
    witness = verified(HERE / "rewrite.terms.gz", "38e46e48a5ff3d54a089e7db384521a12e49192a794949867790e7ef5815d735")
    mentions = verified(HERE / "mentioned.txt", "e3c7f90110fa900c3a9c931f6b0640c5653c2b812a964fe81d52c592ecd1df7d")
    complete = verified(HERE.parent / "complete-mir/complete.terms.gz",
                        "9914fd38873c588447ac477a27af6422bf61725bffe12f70ce1d69c1930cfdfd")
    check(source, witness, list(map(int, mentions.splitlines())), complete)
    quote = root / "rattle/bootstrap/recheck/quote.awk"
    verified(quote, "8e6421adaa1e3e0bbc37117ed3c723692ecfbeaa5c2950984fbc3b6d177c5e46")
    dst = root / "rattle/tools/arm64-asm/proofs/zip-optimizer-check"
    with tempfile.TemporaryDirectory() as temp:
        dst_src = Path(temp) / "src"
        dst_src.mkdir()
        (dst_src / "Lib.antt").touch()
        subprocess.run(["awk", "-v", "crates=Quoted-0.code", "-v", "terms=RattleGenerated.Terms",
                        "-f", str(quote)], cwd=temp, input=source, check=True, env=dict(os.environ, LC_ALL="C"))
        for path in dst_src.glob("*.antt"):
            if path.name == "Indices.antt":
                continue
            text = path.read_text().replace("Build.", "ZipGraceOptimizer.")
            if path.name == "Lib.antt":
                text += "pub mod Crates\n" + (dst / "modules").read_text()
            (dst / "src" / path.name).write_text(text)


if __name__ == "__main__":
    prepare(Path(sys.argv[1]).resolve())
