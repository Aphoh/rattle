#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Observe the conditional copy in the pinned Bits::fill_last on Grace."""

import argparse
import hashlib
import os
from pathlib import Path
import runpy
import signal
import tempfile
import zlib

startup = Path(__file__).resolve().parents[2] / "zip-grace/fixture/trace-arguments.py"
helpers = runpy.run_path(str(startup))
ptrace = helpers["ptrace"]
general_registers = helpers["general_registers"]
PTRACE_CONT = 7
PTRACE_POKETEXT = 4
PTRACE_SINGLESTEP = 9
BRANCH = 0x41C6B8
BRANCH_REGISTER = {
    "3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866": 9,
    "8d42c1048e677ea73125c1f9fb651c09987483695353dc6584c6fb9ddec1b169": 9,
    "ea226b358bb92b8025d5a6a2781e7b566606c634f97e8facd2a1ed3aa3646d74": 10,
}


def wait_for_trap(pid):
    _, status = os.waitpid(pid, 0)
    if not os.WIFSTOPPED(status) or os.WSTOPSIG(status) != signal.SIGTRAP:
        raise RuntimeError(f"expected the traced process to stop with SIGTRAP, got {status}")


def stop_child(pid):
    try:
        waited, status = os.waitpid(pid, os.WNOHANG)
    except ChildProcessError:
        return
    if waited and (os.WIFEXITED(status) or os.WIFSIGNALED(status)):
        return
    os.kill(pid, signal.SIGKILL)
    os.waitpid(pid, 0)


def trace(binary, data, branch_register):
    with tempfile.TemporaryFile() as stdin, tempfile.TemporaryFile() as stdout:
        stdin.write(zlib.compress(data))
        stdin.seek(0)
        pid = os.fork()
        if pid == 0:
            try:
                os.dup2(stdin.fileno(), 0)
                os.dup2(stdout.fileno(), 1)
                ptrace(helpers["PTRACE_TRACEME"], 0)
                os.execve(binary, [str(binary)], {})
            finally:
                os._exit(127)

        counts = set()
        try:
            wait_for_trap(pid)
            ptrace(helpers["PTRACE_SETOPTIONS"], pid, 0, helpers["PTRACE_O_EXITKILL"])
            original = ptrace(helpers["PTRACE_PEEKDATA"], pid, BRANCH)
            if original & 0xFFFFFFFF != (0xB5000040 | branch_register):
                raise RuntimeError("the expected CBNZ instruction is absent")
            breakpoint = (original & ~0xFFFFFFFF) | 0xD4200000
            ptrace(PTRACE_POKETEXT, pid, BRANCH, breakpoint)
            while True:
                ptrace(PTRACE_CONT, pid)
                _, status = os.waitpid(pid, 0)
                if os.WIFEXITED(status) or os.WIFSIGNALED(status):
                    if not os.WIFEXITED(status) or os.WEXITSTATUS(status) != 0:
                        raise RuntimeError(f"decompression exited with wait status {status}")
                    break
                if os.WSTOPSIG(status) != signal.SIGTRAP:
                    raise RuntimeError(f"unexpected stop {os.WSTOPSIG(status)}")
                registers = general_registers(pid)
                count = registers[20]
                if registers[32] != BRANCH or count >= 8 or registers[branch_register] != int(count != 0):
                    raise RuntimeError("the observed conditional copy has unexpected machine state")
                counts.add(count)
                ptrace(PTRACE_POKETEXT, pid, BRANCH, original)
                ptrace(PTRACE_SINGLESTEP, pid)
                wait_for_trap(pid)
                next_pc = general_registers(pid)[32]
                if next_pc != (0x41C6C0 if count else 0x41C6BC):
                    raise RuntimeError(f"unexpected branch successor {next_pc:#x}")
                ptrace(PTRACE_POKETEXT, pid, BRANCH, breakpoint)
        finally:
            stop_child(pid)

        stdout.seek(0)
        if stdout.read() != data:
            raise RuntimeError("native decompression bytes differ from input")
    return counts


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("elf", type=Path)
    binary = parser.parse_args().elf.resolve()
    digest = hashlib.sha256(binary.read_bytes()).hexdigest()
    if digest not in BRANCH_REGISTER:
        parser.error("the ELF hash does not match a recorded build")
    if os.uname().machine != "aarch64" or os.sysconf("SC_PAGE_SIZE") != 65536:
        parser.error("expected AArch64 Linux with 64 KiB pages")
    print(f"ELF SHA-256 {digest}")
    observed = set()
    for size in range(256):
        data = bytes(range(size))
        counts = trace(binary, data, BRANCH_REGISTER[digest])
        for count in sorted(counts - observed):
            print(f"input size {size}: x20={count}, {'copy' if count else 'skip'}")
        observed.update(counts)
        if 0 in observed and any(observed):
            return
    parser.exit(1, "the fixture series did not reach both branch outcomes\n")


if __name__ == "__main__":
    main()
