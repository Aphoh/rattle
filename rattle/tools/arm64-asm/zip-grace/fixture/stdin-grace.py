#!/usr/bin/env python3
"""Exercise stdin edge cases on the exact pinned Grace executable."""
import array
import fcntl
import hashlib
import os
import platform
import random
import subprocess
import sys
import termios
import time
import zlib
from pathlib import Path

ELF_HASH = "3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866"
elf = Path(sys.argv[1]).resolve()
digest = hashlib.sha256(elf.read_bytes()).hexdigest()
assert digest == ELF_HASH, digest
assert platform.machine() == "aarch64", platform.machine()
assert os.sysconf("SC_PAGE_SIZE") == 65536, os.sysconf("SC_PAGE_SIZE")
cpuinfo = Path("/proc/cpuinfo").read_text()
assert any(line.split(":")[-1].strip() == "0xd4f" for line in cpuinfo.splitlines() if line.startswith("CPU part"))
print(f"{platform.machine()} {platform.release()}, 65536-byte pages, Grace 0xd4f")
print(f"ELF SHA-256 {digest}")

def check_stream(label, compressed, expected, status):
    child = subprocess.run([str(elf)], input=compressed, capture_output=True, timeout=10)
    assert (child.returncode, child.stdout) == (status, expected), (
        label, child.returncode, len(child.stdout), child.stderr
    )
    print(f"{label}: PASS ({len(expected)} output bytes, status {status})")


rng = random.Random(1971)
window = rng.randbytes(32768)
for size in (0, 1, 32767, 32768, 32769, 65535, 65536, 65537):
    data = (window * 3)[:size]
    check_stream(f"boundary size {size}", zlib.compress(data), data, 0)
valid = zlib.compress(b"a repeated run\n" * 25000)
check_stream("corrupt checksum", valid[:-1] + bytes([valid[-1] ^ 1]), b"", 2)
check_stream("truncated checksum", valid[:-1], b"", 2)
check_stream("empty compressed input", b"", b"", 2)

expected = b"Grace stdin short read and EOF\n" * 127
compressed = zlib.compress(expected)
read_fd, write_fd = os.pipe()
try:
    with subprocess.Popen([str(elf)], stdin=read_fd, stdout=subprocess.PIPE, stderr=subprocess.PIPE) as child:
        os.close(read_fd)
        read_fd = -1
        assert os.write(write_fd, compressed[:7]) == 7
        remaining = array.array("i", [0])
        deadline = time.monotonic() + 10
        while True:
            fcntl.ioctl(write_fd, termios.FIONREAD, remaining, True)
            if remaining[0] == 0:
                break
            assert child.poll() is None, child.returncode
            assert time.monotonic() < deadline, "child did not consume the initial pipe fragment"
            time.sleep(0.005)
        assert os.write(write_fd, compressed[7:]) == len(compressed) - 7
        os.close(write_fd)
        write_fd = -1
        output, stderr = child.communicate(timeout=10)
        assert child.returncode == 0 and output == expected, (child.returncode, stderr, len(output))
finally:
    for fd in (read_fd, write_fd):
        if fd >= 0:
            os.close(fd)
print(f"short read of 7 bytes, later input and EOF: PASS ({len(expected)} output bytes, status 0)")

directory = os.open("/", os.O_RDONLY | os.O_DIRECTORY)
try:
    child = subprocess.run([str(elf)], stdin=directory, capture_output=True, timeout=10)
    assert child.returncode == 1 and child.stdout == b"", (child.returncode, child.stdout, child.stderr)
finally:
    os.close(directory)
print("stdin returns EISDIR: PASS (empty stdout, status 1)")

with open("/dev/full", "wb", buffering=0) as full:
    child = subprocess.run([str(elf)], input=compressed, stdout=full, stderr=subprocess.PIPE, timeout=10)
    assert child.returncode == 1, (child.returncode, child.stderr)
print("stdout returns ENOSPC: PASS (status 1)")
