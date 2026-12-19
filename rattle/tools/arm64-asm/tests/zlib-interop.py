#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Prepare test data and check the native program's output on a separate host."""
import argparse
import io
import random
import tarfile
import zlib
from pathlib import Path


def corpus():
    rng = random.Random(1234)
    return {
        "empty": b"",
        "single": b"\0",
        "text": b"Rattle zlib\n" * 4096,
        "window": rng.randbytes(32768) * 2,
        "below": rng.randbytes(65535),
        "at": rng.randbytes(65536),
        "above": rng.randbytes(65537),
        "long": bytes(range(256)) * 4096,
    }


def prepare(path):
    with tarfile.open(path, "w:gz") as archive:
        for name, data in corpus().items():
            stream = zlib.compress(data)
            corrupt = stream[:-1] + bytes([stream[-1] ^ 1])
            for suffix, content in [("raw", data), ("z", stream), ("bad", corrupt)]:
                item = tarfile.TarInfo(f"cases/{name}.{suffix}")
                item.size = len(content)
                archive.addfile(item, io.BytesIO(content))


def check(path):
    count = 0
    with tarfile.open(path, "r:gz") as archive:
        for name, data in corpus().items():
            for level in range(11):
                member = f"streams/{name}.{level}.z"
                stream = archive.extractfile(member).read()
                decoder = zlib.decompressobj()
                output = decoder.decompress(stream, len(data) + 1)
                if not decoder.eof or decoder.unused_data or output != data:
                    raise ValueError(f"invalid or mismatched {member}")
                count += 1
    print(f"Python zlib {zlib.ZLIB_RUNTIME_VERSION} validated all {count} streams")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["prepare", "check"])
    parser.add_argument("archive", type=Path)
    args = parser.parse_args()
    (prepare if args.action == "prepare" else check)(args.archive)
