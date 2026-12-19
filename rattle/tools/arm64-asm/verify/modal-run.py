# SPDX-License-Identifier: Apache-2.0
"""Run static AArch64 ELF files on Modal arm64 and report each exit status.

    modal run tools/arm64-asm/verify/modal-run.py --elf A.elf [--elf B.elf ...]

Needs Modal 1.7 or later for `platform="linux/arm64"`.
"""

import hashlib
from pathlib import Path

import modal

app = modal.App("rattle-arm64-elf")
image = modal.Image.debian_slim(python_version="3.12", platform="linux/arm64")


@app.function(image=image, timeout=600)
def run(name: str, data: bytes) -> dict:
    import os
    import platform
    import subprocess

    path = f"/tmp/{name}"
    with open(path, "wb") as f:
        f.write(data)
    os.chmod(path, 0o755)
    done = subprocess.run([path], capture_output=True, timeout=300)
    cpu = ""
    try:
        cpu = next(l for l in open("/proc/cpuinfo") if l.lower().startswith("cpu part")).strip()
    except (OSError, StopIteration):
        pass
    return {
        "machine": platform.machine(),
        "page": os.sysconf("SC_PAGE_SIZE"),
        "kernel": platform.release(),
        "cpu": cpu,
        "status": done.returncode,
        "stdout": done.stdout.decode(errors="replace"),
        "stderr": done.stderr.decode(errors="replace"),
    }


@app.local_entrypoint()
def main(elf: str):
    for item in elf.split(","):
        data = Path(item).read_bytes()
        r = run.remote(Path(item).name, data)
        print(f"Modal arm64, {r['page'] // 1024} KiB pages ({r['machine']}, {r['kernel']}, {r['cpu']}): "
              f"{Path(item).name} sha256 {hashlib.sha256(data).hexdigest()} exit {r['status']}")
        if r["stdout"] or r["stderr"]:
            print(r["stdout"] + r["stderr"])
