"""Measure the blocked read and reply on the captured x86 cat ELF."""
import hashlib
import os
from pathlib import Path
import subprocess
import time

elf = Path("cat").resolve()
print("SHA256", hashlib.sha256(elf.read_bytes()).hexdigest())
payload = b"rattle stdin replay\n"
with subprocess.Popen([str(elf)], stdin=subprocess.PIPE, stdout=subprocess.PIPE) as process:
    try:
        for _ in range(100):
            if process.poll() is not None:
                raise RuntimeError("cat exited before the pipe supplied bytes")
            proc = Path(f"/proc/{process.pid}")
            syscall = (proc / "syscall").read_text().split()
            if len(syscall) == 9 and syscall[0] == "0":
                base = next(
                    int(line.split()[0].split("-")[0], 16)
                    for line in (proc / "maps").read_text().splitlines()
                    if len(line.split()) == 6 and line.split()[2] == "00000000"
                    and Path(line.split()[5]) == elf
                )
                fd, buffer, count = (int(argument, 16) for argument in syscall[1:4])
                relative_pc = int(syscall[-1], 16) - base
                assert fd == 0 and count == 4096 and relative_pc == 0x3CFC
                print(f"read(fd={fd}, count={count}) blocked at _read+0xc (ELF VA {relative_pc:#x})")
                break
            time.sleep(0.01)
        else:
            raise RuntimeError("no matching held read syscall")
        output, _ = process.communicate(payload, timeout=3)
        assert output == payload and process.returncode == 0
        print("Output matched the input after the read reply; exit status 0")
    finally:
        if process.poll() is None:
            process.kill()
            process.wait()
