# SPDX-License-Identifier: Apache-2.0
"""Run static AArch64 ELF files on Modal arm64 and report each exit status.

    modal run tools/arm64-asm/verify/modal-run.py --elf A.elf[,B.elf ...] [--launches]

With `--launches`, each ELF is also started with other argv and environments (argc = 0,
empty strings, many and long arguments, a large environment), as `add_exits` covers.

Needs Modal 1.7 or later for `platform="linux/arm64"`.
"""

import hashlib
from pathlib import Path

import modal

app = modal.App("rattle-arm64-elf")
image = modal.Image.debian_slim(python_version="3.12", platform="linux/arm64")


def launches(path: str) -> list:
    many = [f"arg{i}" * (i % 7) for i in range(2000)]
    big_env = {f"V{i}": "x" * (i % 300) for i in range(1000)}
    return [
        ("argc=0", [], {}),
        ("empty strings", [path, "", "", ""], {"": ""}),
        ("2000 arguments", [path] + many, {}),
        ("one 100 KiB argument", [path, "a" * 102400], {}),
        ("1000 environment variables", [path], big_env),
    ]


# Through libc, since Python refuses an empty argv.
def spawn(path: str, argv: list, env: dict) -> int:
    import ctypes
    import os

    libc = ctypes.CDLL(None, use_errno=True)
    words = lambda xs: (ctypes.c_char_p * (len(xs) + 1))(*[x.encode() for x in xs], None)
    pid = ctypes.c_int()
    err = libc.posix_spawn(ctypes.byref(pid), path.encode(), None, None,
                           words(argv), words([f"{k}={v}" for k, v in env.items()]))
    if err:
        raise OSError(err, os.strerror(err))
    return os.waitstatus_to_exitcode(os.waitpid(pid.value, 0)[1])


@app.function(image=image, timeout=600)
def run(name: str, data: bytes, more: bool = False) -> dict:
    import os
    import platform
    import subprocess

    path = f"/tmp/{name}"
    with open(path, "wb") as f:
        f.write(data)
    os.chmod(path, 0o755)
    done = subprocess.run([path], capture_output=True, timeout=300)
    others = [(what, spawn(path, argv, env)) for what, argv, env in launches(path)] if more else []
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
        "launches": others,
    }


@app.local_entrypoint()
def main(elf: str, launches: bool = False):
    for item in elf.split(","):
        data = Path(item).read_bytes()
        r = run.remote(Path(item).name, data, launches)
        print(f"Modal arm64, {r['page'] // 1024} KiB pages ({r['machine']}, {r['kernel']}, {r['cpu']}): "
              f"{Path(item).name} sha256 {hashlib.sha256(data).hexdigest()} exit {r['status']}")
        for what, status in r["launches"]:
            print(f"  {what}: exit {status}")
        if r["stdout"] or r["stderr"]:
            print(r["stdout"] + r["stderr"])
