import hashlib
import os
import subprocess
import sys
import zlib

if len(sys.argv) != 2:
    raise SystemExit(f"usage: {sys.argv[0]} FIXED_DECOMPRESS_ELF")
elf = os.path.abspath(sys.argv[1])
expected_hash = "3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866"
with open(elf, "rb") as binary:
    digest = hashlib.file_digest(binary, "sha256").hexdigest()
assert digest == expected_hash, digest
compressed = bytes.fromhex("78016200040400fbff0000000000050001")
expected = bytes(5)
standard = zlib.decompress(compressed)
assert standard == expected
run = subprocess.run([elf], input=compressed, capture_output=True, timeout=15)
print(f"machine={os.uname().machine} kernel={os.uname().release} page_size={os.sysconf('SC_PAGE_SIZE')}")
print(f"elf_sha256={digest}")
print("input_hex=" + compressed.hex())
print(f"status={run.returncode} output_bytes={len(run.stdout)} output_sha256={hashlib.sha256(run.stdout).hexdigest()}")
assert run.returncode == 0 and run.stdout == standard, run.stderr
print("passed")
