# SPDX-License-Identifier: Apache-2.0
"""Check the quoted allocator exit and the generated scan certificates."""
import argparse
import gzip
import hashlib
from pathlib import Path
import subprocess
import sys

MIR_SHA256 = "d0e260b6e949a9845a845ce2e1cb12e0aef5fba4794c9c2be04754e8fb6e432f"
ALLOCATOR = "after rt_f2 33f1fca738b97989 heap::alloc::kept::take [] Function {"
MIR_RETURN = "0 Return(Constant(RawPointer, 0))"
ANTT_RETURN = "return_statement = return (constant raw_pointer 0)"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mir", type=Path)
    parser.add_argument("project", type=Path)
    args = parser.parse_args()
    capture = gzip.decompress(args.mir.read_bytes())
    if hashlib.sha256(capture).hexdigest() != MIR_SHA256:
        raise ValueError("the capture differs from the pinned MIR")
    functions = capture.decode().split("\nafter ")
    allocator = [s for s in functions[1:] if ("after " + s).startswith(ALLOCATOR)]
    if len(allocator) != 1 or allocator[0].rstrip().splitlines()[-1] != MIR_RETURN:
        raise ValueError("the allocator exit differs from the quoted return")
    quoted = (args.project / "src" / "MirNull.antt").read_text().splitlines()
    if ANTT_RETURN not in quoted:
        raise ValueError("the allocator return statement differs from its capture")
    certificates = subprocess.check_output(
        [sys.executable, "-B", args.project / "build-scan.py"],
    )
    if not (args.project / "src" / "Scan.antt").read_bytes().endswith(certificates):
        raise ValueError("the generated scan certificates differ")
    print("allocator capture and generated certificates: passed")


if __name__ == "__main__":
    main()
