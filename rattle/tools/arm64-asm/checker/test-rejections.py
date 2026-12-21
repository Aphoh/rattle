#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Check that two ELF mutations and one bad frame certificate are rejected."""

import argparse
import hashlib
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile

CHECKER = Path(__file__).resolve().parent
FIXED_ELF = "3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866"


def reject(checker: Path, prepared: Path, elf: Path, diagnostic: str) -> None:
    run = subprocess.run(
        ["sh", str(checker / "replay.sh"), str(prepared), str(elf)],
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    )
    for line in run.stdout.splitlines():
        if run.returncode != 0 and diagnostic in line:
            print(f"{elf.name}: {line}")
            return
    raise SystemExit(f"expected rejection in {diagnostic}\n{run.stdout}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("prepared_source", type=Path)
    parser.add_argument("baseline_elf", type=Path)
    args = parser.parse_args()
    prepared = args.prepared_source.resolve()
    elf = args.baseline_elf.resolve()
    original = elf.read_bytes()
    if hashlib.sha256(original).hexdigest() != FIXED_ELF:
        parser.error("expected the original pinned ELF")

    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        redirected = work / "redirected.elf"
        subprocess.run(
            ["python3", str(CHECKER / "redirect-repeat.py"), str(elf), str(redirected)],
            check=True,
        )
        reject(CHECKER, prepared, redirected, "TypeMismatch: in `calls_zero_tail`")

        reader = runpy.run_path(str(CHECKER / "frame-profile.py"))
        image = bytearray(original)
        offset = reader["executable_offset"](image, 0x421C40, 4)
        word = reader["WORD"]
        if word.unpack_from(image, offset) != (0xD65F03C0,):
            parser.error("expected a RET at the Table::new epilogue")
        word.pack_into(image, offset, 0xD4200000)
        nonreturn = work / "nonreturn.elf"
        nonreturn.write_bytes(image)
        reject(CHECKER, prepared, nonreturn, "TypeMismatch: in `run_epilogue`")

        perturbed = work / "checker"
        shutil.copytree(CHECKER, perturbed)
        (work / "zip-grace").symlink_to(CHECKER.parent / "zip-grace", target_is_directory=True)
        profile = perturbed / "frame-profile.py"
        source = profile.read_text()
        expected = "local_bytes = {allocation}"
        if source.count(expected) != 1:
            parser.error("expected one generated frame-size field")
        profile.write_text(source.replace(expected, "local_bytes = {allocation + 16}"))
        reject(perturbed, prepared, elf, "TypeMismatch: in `enters_empty_table_builder`")


if __name__ == "__main__":
    main()
