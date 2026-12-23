"""Run the existing Hanging.reader ELF bytes from Run.elf_with on the host."""
import hashlib
import platform
import subprocess
import time
from pathlib import Path

if platform.machine() != "x86_64":
    raise SystemExit("This replay requires x86_64")

code = bytes.fromhex("48 89 e6 b2 02 0f 05 b8 e7 00 00 00 0f 05")

def le(width, value):
    return value.to_bytes(width, "little")

size = le(8, 120 + len(code))
header = (
    bytes.fromhex("7f 45 4c 46 02 01 01") + bytes(9)
    + bytes.fromhex("02 00 3e 00 01 00 00 00")
    + le(8, 0x400000 + 120) + le(8, 64) + bytes(12)
    + bytes.fromhex("40 00 38 00 01 00") + bytes(6)
)
segment = (
    bytes.fromhex("01 00 00 00 05 00 00 00")
    + le(8, 0) + le(8, 0x400000) + le(8, 0x400000)
    + size + size + le(8, 4096)
)
assert len(header + segment) == 120
data = header + segment + code
elf = Path("hanging-reader.elf").resolve()
elf.write_bytes(data)
elf.chmod(0o700)
print(f"ELF SHA256 {hashlib.sha256(data).hexdigest()}")
with subprocess.Popen([str(elf)], stdin=subprocess.PIPE) as run:
    try:
        status = Path(f"/proc/{run.pid}/syscall")
        for _ in range(100):
            if run.poll() is not None:
                raise RuntimeError("the reader ended before the pipe supplied input")
            fields = status.read_text().split()
            if len(fields) == 9 and fields[0] == "0":
                assert int(fields[1], 16) == 0 and int(fields[3], 16) == 2
                assert int(fields[-1], 16) == 0x40007F
                print("Linux x86-64 blocked in read(fd=0, count=2) with saved instruction pointer 0x40007f")
                break
            time.sleep(0.01)
        else:
            raise RuntimeError("could not observe the read syscall")
        run.communicate(b"AB", timeout=2)
        assert run.returncode == 0
        print("Reader exited with status 0 after input was supplied")
    finally:
        if run.poll() is None:
            run.kill()
            run.wait()
