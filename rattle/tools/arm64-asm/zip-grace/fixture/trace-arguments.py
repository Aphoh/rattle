#!/usr/bin/env python3
"""Check the linked startup against the actual launch stack."""
import ctypes
import hashlib
import os
import signal
import struct
import sys
from pathlib import Path

PTRACE_TRACEME = 0
PTRACE_PEEKDATA = 2
PTRACE_SYSCALL = 24
PTRACE_SETOPTIONS = 0x4200
PTRACE_GETREGSET = 0x4204
PTRACE_GET_SYSCALL_INFO = 0x420E
PTRACE_O_TRACESYSGOOD = 1
PTRACE_O_EXITKILL = 1 << 20
PTRACE_SYSCALL_INFO_ENTRY = 1
PTRACE_SYSCALL_INFO_EXIT = 2
NT_ARM_TLS = 0x401
NT_PRSTATUS = 1

libc = ctypes.CDLL(None, use_errno=True)
raw_ptrace = libc.ptrace
raw_ptrace.argtypes = [ctypes.c_ulong, ctypes.c_ulong, ctypes.c_void_p, ctypes.c_void_p]
raw_ptrace.restype = ctypes.c_long


class Iovec(ctypes.Structure):
    _fields_ = [("base", ctypes.c_void_p), ("length", ctypes.c_size_t)]


def ptrace(op, pid, addr=0, data=0):
    result = raw_ptrace(op, pid, addr, data)
    if result == -1:
        err = ctypes.get_errno()
        raise OSError(err, os.strerror(err))
    return result


def tls_pointer(pid):
    value = ctypes.c_uint64()
    buffer = Iovec(ctypes.addressof(value), ctypes.sizeof(value))
    ptrace(PTRACE_GETREGSET, pid, NT_ARM_TLS, ctypes.byref(buffer))
    assert buffer.length == ctypes.sizeof(value), buffer.length
    return value.value


def general_registers(pid):
    values = (ctypes.c_uint64 * 34)()
    buffer = Iovec(ctypes.addressof(values), ctypes.sizeof(values))
    ptrace(PTRACE_GETREGSET, pid, NT_PRSTATUS, ctypes.byref(buffer))
    assert buffer.length == ctypes.sizeof(values), buffer.length
    return values


def stack_mapping(pid):
    for line in Path(f"/proc/{pid}/maps").read_text().splitlines():
        fields = line.split()
        if fields[-1] == "[stack]":
            first, end = fields[0].split("-")
            return int(first, 16), int(end, 16)
    raise AssertionError("missing process stack mapping")


def expected_stack_top(pid, sp):
    argc = ptrace(PTRACE_PEEKDATA, pid, sp)
    assert 0 <= argc <= 256, argc
    argv = [ptrace(PTRACE_PEEKDATA, pid, sp + 8 * (i + 1)) for i in range(argc)]
    assert ptrace(PTRACE_PEEKDATA, pid, sp + 8 * (argc + 1)) == 0
    env = []
    for i in range(256):
        ptr = ptrace(PTRACE_PEEKDATA, pid, sp + 8 * (argc + 2 + i))
        if ptr == 0:
            break
        env.append(ptr)
    else:
        raise AssertionError("missing envp terminator")
    last = max(argv + env, default=0)
    if last == 0:
        return argc, len(env), 0
    for offset in range(4096):
        address = last + offset
        word = ptrace(PTRACE_PEEKDATA, pid, address & ~7)
        if (word >> (8 * (address & 7))) & 255 == 0:
            return argc, len(env), address + 1 + 0x2400
    raise AssertionError("missing final string terminator")


def trace(exe, stream, output, populated, trace_vm=False):
    with open(exe, "rb") as binary:
        assert hashlib.sha256(binary.read()).hexdigest() == (
            "3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866"
        )
    assert os.uname().machine == "aarch64"
    assert os.sysconf("SC_PAGE_SIZE") == 65536
    expected = None
    argc = envc = argv = envp = sp = None
    selected = None
    tls = None
    sizing_buffer = soft = expected_probe = None
    before_probe = None
    probe_answered = False
    sigpipe_ignored = False
    read_calls = 0
    input_mapping = None
    pid = os.fork()
    if pid == 0:
        try:
            with open(stream, "rb") as fin, open(output, "wb") as fout:
                os.dup2(fin.fileno(), 0)
                os.dup2(fout.fileno(), 1)
                ptrace(PTRACE_TRACEME, 0)
                argv = [exe, "", "second argument", "z" * 721] if populated else [exe]
                env = {"FIRST": "first", "TAIL": "y" * 439} if populated else {}
                os.execve(exe, argv, env)
        except OSError as exc:
            print(str(exc), file=sys.stderr)
            os._exit(127)

    _, status = os.waitpid(pid, 0)
    if not os.WIFSTOPPED(status) or os.WSTOPSIG(status) != signal.SIGTRAP:
        raise ValueError("traced exec did not stop")

    ptrace(PTRACE_SETOPTIONS, pid, 0, PTRACE_O_TRACESYSGOOD | PTRACE_O_EXITKILL)
    deliver = 0
    pending = None
    while True:
        ptrace(PTRACE_SYSCALL, pid, 0, deliver)
        _, status = os.waitpid(pid, 0)
        if os.WIFEXITED(status):
            assert expected is not None and selected == expected, (selected, expected)
            assert argv == sp + 8, (argv, sp)
            assert envp == sp + 8 * (argc + 2), (envp, sp, argc)
            assert (argc, envc) == ((4, 2) if populated else (1, 0)), (argc, envc)
            assert tls == 0x47eff0, tls
            assert probe_answered and expected_probe is not None
            assert sigpipe_ignored
            assert input_mapping is not None
            assert read_calls > 0
            print(f"argc={argc} envc={envc} stack-top={selected:#x} argv={argv:#x} envp={envp:#x} tls={tls:#x} exit={os.WEXITSTATUS(status)}")
            return os.WEXITSTATUS(status)
        if os.WIFSIGNALED(status):
            signum = os.WTERMSIG(status)
            print(f"signal {signum}")
            return 128 + signum

        stop = os.WSTOPSIG(status)
        deliver = 0 if stop == signal.SIGTRAP | 0x80 else stop
        if deliver:
            continue
        info = ctypes.create_string_buffer(88)
        ptrace(PTRACE_GET_SYSCALL_INFO, pid, len(info), ctypes.byref(info))
        op, arch, pc, _sp = struct.unpack_from("=B3xIQQ", info)
        if arch != 0xC00000B7:
            raise ValueError(f"expected AArch64 audit architecture, got {arch:#x}")
        if op == PTRACE_SYSCALL_INFO_ENTRY:
            number, *args = struct.unpack_from("=7Q", info, 24)
            pending = number
            if trace_vm and number in [215, 216, 222]:
                print(f"vm call {number} pc={pc - 4:#x} args={[hex(a) for a in args]}")
            if pc - 4 == 0x4103e4 and number == 261:
                # The query makes a 16-byte frame beneath the original launch SP.
                sp = _sp + 16
                argc, envc, expected = expected_stack_top(pid, sp)
            if pc - 4 == 0x410578 and number == 261:
                sizing_buffer = _sp + 16
                assert _sp + 128 == sp
                assert args[:4] == [0, 3, 0, sizing_buffer]
                selected = ptrace(PTRACE_PEEKDATA, pid, 0x4600a8)
                argv = ptrace(PTRACE_PEEKDATA, pid, 0x460050)
                envp = ptrace(PTRACE_PEEKDATA, pid, 0x460058)
                assert ptrace(PTRACE_PEEKDATA, pid, 0x460060) == envp + 8 * (envc + 1)
                tls = tls_pointer(pid)
                for address in range(tls - 64, tls + 80, 8):
                    assert ptrace(PTRACE_PEEKDATA, pid, address) == 0, hex(address)
            if pc - 4 == 0x410594 and number == 179:
                assert soft is not None and args[0] == sizing_buffer
                assert _sp + 128 == sp
            if pc - 4 == 0x410618 and number == 135:
                assert args[:4] == [3, expected_probe, 0, 8], (args, expected_probe)
                before_probe = stack_mapping(pid)
            if pc - 4 == 0x4104ec:
                assert probe_answered and _sp == sp
                assert number == 134 and args[:4] == [signal.SIGPIPE, 0x440000, 0, 8]
                assert ptrace(PTRACE_PEEKDATA, pid, args[1]) == 1
                limit_register = expected_probe + 0x31000
                registers = general_registers(pid)
                assert registers[28] == limit_register, (registers[28], limit_register)
                assert registers[30] == 0x410030
                assert tls_pointer(pid) == tls
                stack_top = max(selected, sp)
                contents = [ptrace(PTRACE_PEEKDATA, pid, address)
                            for address in range(0x47efb0, 0x47efe0, 8)]
                assert contents == [limit_register, limit_register, stack_top, 1,
                                    limit_register, stack_top], contents
            if pc - 4 == 0x410b50 and input_mapping is None:
                assert number == 222
                assert args == [0, 1 << 20, 3, 0x22, (1 << 64) - 1, 0], args
            if pc - 4 == 0x4383b4:
                frame = _sp + 16
                registers = general_registers(pid)
                assert registers[19] == frame + 1792
                assert registers[30] == 0x412834
                assert ptrace(PTRACE_PEEKDATA, pid, _sp + 8) == 0x412834
                base = ptrace(PTRACE_PEEKDATA, pid, frame + 1792)
                capacity = ptrace(PTRACE_PEEKDATA, pid, frame + 1808)
                used = ptrace(PTRACE_PEEKDATA, pid, frame + 96)
                assert 0 <= used <= capacity
                available = capacity - used
                destination = base + used if available else 1
                assert number == 63 and args[:3] == [0, destination, available]
                assert ptrace(PTRACE_PEEKDATA, pid, frame + 1384) == available
                assert ptrace(PTRACE_PEEKDATA, pid, frame + 1392) == destination
                if read_calls == 0:
                    assert base == input_mapping + 64 and capacity == 524288 and used == 0
                    assert ptrace(PTRACE_PEEKDATA, pid, base - 16) == input_mapping
                    assert ptrace(PTRACE_PEEKDATA, pid, base - 8) == input_mapping + (1 << 20)
                    print(f"initial read buffer={base:#x}, mapping header checked")
                if trace_vm:
                    print(f"read buffer address={base:#x}")
                read_calls += 1
        elif op == PTRACE_SYSCALL_INFO_EXIT:
            result, is_error = struct.unpack_from("=qB", info, 24)
            if trace_vm and pending in [215, 216, 222]:
                print(f"vm reply {pending} result={result:#x}")
            if pc - 4 == 0x4103e4 and pending == 261:
                assert result == 0 and not is_error, (result, is_error)
            if pc - 4 == 0x410578 and pending == 261:
                assert result == 0 and not is_error, (result, is_error)
                soft = ptrace(PTRACE_PEEKDATA, pid, sizing_buffer) % (1 << 64)
            if pc - 4 == 0x410594 and pending == 179:
                assert result == 0 and not is_error, (result, is_error)
                ram = ptrace(PTRACE_PEEKDATA, pid, sizing_buffer + 32)
                swap = ptrace(PTRACE_PEEKDATA, pid, sizing_buffer + 64)
                available = (ram + swap) % (1 << 64)
                limit = min(soft, max(available, 0x800000), 0x1551154542aa)
                expected_probe = max(selected, sp) - (limit & ~0xfff)
            if pc - 4 == 0x410618 and pending == 135:
                assert result == -22 and is_error, (result, is_error)
                after_probe = stack_mapping(pid)
                start = min(before_probe[0], expected_probe & -65536)
                assert after_probe == (start, before_probe[1]), (before_probe, after_probe, expected_probe)
                probe_answered = True
                print(f"prlimit={soft} clamp={limit} probe={expected_probe:#x} result={result} stack={before_probe[0]:#x}->{start:#x}")
            if pc - 4 == 0x4104ec and pending == 134:
                assert result == 0 and not is_error, (result, is_error)
                sigpipe_ignored = True
                print(f"SIGPIPE ignored at {pc - 4:#x}, restored SP={sp:#x}, stack TLS checked")
            if pc - 4 == 0x410b50 and pending == 222 and input_mapping is None:
                assert not is_error and result > 0 and result % 65536 == 0
                input_mapping = result
                print(f"first mmap: 1048576 bytes, base={result:#x}, 64 KiB aligned")
            if pc - 4 == 0x4383b4 and pending == 63:
                print(f"stdin {read_calls}: capacity={capacity} used={used} count={available} result={result}")
            pending = None
        else:
            raise ValueError(f"unexpected syscall trace operation {op}")


if __name__ == "__main__":
    sys.exit(trace(*sys.argv[1:4], sys.argv[4] == "populated", trace_vm="--vm" in sys.argv[5:]))
