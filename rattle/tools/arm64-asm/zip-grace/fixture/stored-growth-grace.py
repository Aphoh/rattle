# SPDX-License-Identifier: Apache-2.0
"""Check the exact 512 KiB stored-stream witness on Grace."""
import hashlib
import os
from pathlib import Path
import platform
import subprocess
import sys
import tempfile
import zlib

ELF_SHA256 = "3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866"
INPUT_SHA256 = "33c2822f5a48127dae65243eb4ad3cbaf9e1c1bdc329d87fe596e206e8d26eec"


def digest(data):
    return hashlib.sha256(data).hexdigest()


def main():
    executable = Path(sys.argv[1]).resolve()
    assert digest(executable.read_bytes()) == ELF_SHA256
    cpu = Path("/proc/cpuinfo").read_text()
    assert platform.machine() == "aarch64" and "0xd4f" in cpu
    assert os.sysconf("SC_PAGE_SIZE") == 65536
    expected = (bytes(range(251)) * 2090)[:524237]
    encoded = zlib.compress(expected, 0)
    assert len(encoded) == 524288 and digest(encoded) == INPUT_SHA256
    assert encoded[:10] == bytes.fromhex("780100fbff0400000102")
    assert encoded[65536:65546] == bytes.fromhex("1213000580fa7f141516")
    with tempfile.TemporaryFile() as source:
        source.write(encoded)
        source.seek(0)
        result = subprocess.run([executable], stdin=source, capture_output=True, check=True)
    assert result.stdout == expected and result.stderr == b""
    prefix = encoded[7:65538] + encoded[65543:98316]
    assert len(prefix) == 98304 and prefix == result.stdout[:98304]
    print("arch=aarch64 cpu_part=0xd4f linux=" + platform.release() + " page_size=65536")
    print("elf_sha256=" + ELF_SHA256)
    print("input_sha256=" + INPUT_SHA256)
    print("first_window=" + encoded[:10].hex() + " second_window=" + encoded[65536:65546].hex())
    print("output_bytes=524237 output_sha256=" + digest(result.stdout))
    print("two_block_prefix_bytes=98304 prefix_sha256=" + digest(prefix))
    print("passed")


if __name__ == "__main__":
    main()
