#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Render the pinned compiler listing without dropping any MIR items."""
import argparse
import gzip
import hashlib
import os
from pathlib import Path
import re
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
PINNED = {
    "complete.mir": "d1ac682c41a3376f7b9900f0d7b57a3158d6802f1e9054b7088e773d848577de",
    "complete.terms": "9914fd38873c588447ac477a27af6422bf61725bffe12f70ce1d69c1930cfdfd",
    "table.log": "2f5ecc933d836e60d15766aa8742998736781a2420c77e34ff4a7c107e003882",
    "decompress.s": "83671681842b8b74676a7c4c2e758a5beb84853826e6dfe92ee2d37e725d54cb",
}


def verified(label, data, expected):
    if hashlib.sha256(data).hexdigest() != expected:
        raise ValueError(f"wrong SHA-256 for {label}")
    return data


def check_items(listing, ledger):
    first, *items = ledger.splitlines()
    if first != "complete main 99f2443abf5b7e5b units 2":
        raise ValueError("different entry or unit count")
    ids = [int(line.split()[1], 16) for line in items]
    if len(ids) != len(set(ids)) or len(ids) != 792:
        raise ValueError("wrong or duplicate optimized item ids")
    codes = re.findall(r'^"Quoted-(\d+)\.code" = (.*)$', listing, re.M)
    if [i for i, _ in codes] != ["0", "1"]:
        raise ValueError("missing or unknown optimizer unit")
    quoted = []
    for (unit, code), count in zip(codes, (635, 157)):
        functions = code.split("; functions = ")[1].split("; statics = ")[0]
        rows = re.findall(r'record \{0 = (\d+); 1 = "Quoted-(\d+)\.function-(\d+)"\}', functions)
        if [(n, int(index)) for _, n, index in rows] != [(unit, i) for i in range(count)]:
            raise ValueError("incomplete quote of an optimizer unit")
        quoted.extend(int(tag) for tag, _, _ in rows)
    if ids != quoted:
        raise ValueError("function ids differ between the emitter and the quotation")


def prepare(source):
    data = {name: verified(name, gzip.decompress((HERE / (name + ".gz")).read_bytes()), digest)
            for name, digest in PINNED.items()}
    check_items(data["complete.terms"].decode(), data["table.log"].decode())
    rattle = source / "rattle"
    quote = rattle / "bootstrap/recheck/quote.awk"
    verified("quote.awk", quote.read_bytes(), "8e6421adaa1e3e0bbc37117ed3c723692ecfbeaa5c2950984fbc3b6d177c5e46")
    destination = rattle / "tools/arm64-asm/proofs/zip-complete-mir-check/src"
    if not (destination / "Result.antt").is_file():
        raise ValueError("prepare the ZIP proof projects first")
    with tempfile.TemporaryDirectory() as temp:
        scratch = Path(temp)
        (scratch / "src").mkdir()
        (scratch / "src/Lib.antt").touch()
        subprocess.run(["awk", "-v", "crates=Quoted-0.code Quoted-1.code", "-v",
                        "terms=RattleGenerated.Terms", "-f", str(quote)],
                       cwd=scratch, input=data["complete.terms"], check=True,
                       env=dict(os.environ, LC_ALL="C"))
        # The proof checks Crates.value directly. It never uses the index shortcut.
        for path in (scratch / "src").glob("*.antt"):
            if path.name == "Indices.antt":
                continue
            text = path.read_text().replace("Build.", "ZipGraceCompleteMir.")
            if path.name == "Lib.antt":
                text += "pub mod Crates\npub mod Result\nmod Audit\n"
            (destination / path.name).write_text(text)
    print("Prepared both complete optimizer units, 635 + 157 function definitions.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    prepare(parser.parse_args().source.resolve())
