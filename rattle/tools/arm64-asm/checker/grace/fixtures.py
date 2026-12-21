#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Check a native lean-zip executable against independent zlib fixtures on Grace."""

import argparse
import hashlib
import os
from pathlib import Path
import platform
import subprocess
import time
import zlib


def require_equal(actual, expected, label):
    if actual != expected:
        raise ValueError(label)


def decode(binary, name, data, output, status=0):
    run = subprocess.run([binary], input=data, stdout=subprocess.PIPE,
                         stderr=subprocess.PIPE, timeout=20)
    require_equal(run.returncode, status, f"{name}: status {run.returncode}, expected {status}")
    require_equal(run.stdout, output, f"{name}: output differs")
    print(f"{name}: PASS ({len(output)} output bytes, status {status})")


def compressor(data, level, strategy):
    encoder = zlib.compressobj(level=level, strategy=strategy)
    return encoder.compress(data) + encoder.flush()


def native_checks(binary):
    mixed = (bytes(range(256)) * 269) + b"Grace verification\n" * 4096
    for kind, level, strategy, expected in [
        ("stored block", 0, zlib.Z_DEFAULT_STRATEGY, 0),
        ("fixed tree", 6, zlib.Z_FIXED, 1),
        ("dynamic tree", 6, zlib.Z_DEFAULT_STRATEGY, 2),
    ]:
        stream = compressor(mixed, level, strategy)
        require_equal((stream[2] >> 1) & 3, expected, f"zlib did not emit a {kind}")
        decode(binary, kind, stream, mixed)

    for size in (0, 1, 32767, 32768, 32769, 65535, 65536, 65537):
        data = mixed[:size]
        decode(binary, f"boundary size {size}", zlib.compress(data), data)

    stream = zlib.compress(mixed[:3937])
    broken = stream[:-1] + bytes([stream[-1] ^ 1])
    decode(binary, "corrupt checksum", broken, b"", 2)
    decode(binary, "truncated checksum", stream[:-1], b"", 2)
    decode(binary, "empty compressed input", b"", b"", 2)

    with subprocess.Popen([binary], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                          stderr=subprocess.PIPE) as process:
        process.stdin.write(stream[:7])
        process.stdin.flush()
        time.sleep(0.05)
        output, _ = process.communicate(stream[7:], timeout=20)
        require_equal(process.returncode, 0, "short read: status differs")
        require_equal(output, mixed[:3937], "short read: output differs")
    print("short input write of 7 bytes followed by more input and EOF: PASS")

    directory_fd = os.open(".", os.O_RDONLY)
    try:
        result = subprocess.run([binary], stdin=directory_fd, stdout=subprocess.PIPE, timeout=20)
    finally:
        os.close(directory_fd)
    require_equal(result.returncode, 1, "stdin EISDIR: status differs")
    require_equal(result.stdout, b"", "stdin EISDIR: output differs")
    print("stdin EISDIR: PASS")

    with open("/dev/full", "wb") as full:
        result = subprocess.run([binary], input=stream, stdout=full, timeout=20)
    require_equal(result.returncode, 1, "stdout ENOSPC: status differs")
    print("stdout ENOSPC: PASS")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("elf", type=Path)
    args = parser.parse_args()

    machine = platform.machine()
    page_size = os.sysconf("SC_PAGE_SIZE")
    cpuinfo = Path("/proc/cpuinfo").read_text(encoding="utf-8")
    cpu_parts = {line.split(":", 1)[1].strip() for line in cpuinfo.splitlines()
                 if line.startswith("CPU part")}
    if machine != "aarch64" or page_size != 65536 or cpu_parts != {"0xd4f"}:
        parser.exit(1, f"expected Grace with 64 KiB pages, got {machine}, {page_size}, {sorted(cpu_parts)}\n")
    binary = args.elf.resolve()
    print(f"{machine} {platform.release()}, {page_size}-byte pages, Grace 0xd4f")
    print(f"ELF SHA-256 {hashlib.sha256(binary.read_bytes()).hexdigest()}")
    native_checks(binary)


if __name__ == "__main__":
    main()
