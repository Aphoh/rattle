#!/usr/bin/env python3
"""Check the linked argument stores against the actual launch stack."""
import ctypes
import hashlib
import os
import signal
import struct
import sys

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


def trace(exe, stream, output, populated):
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
            if pc - 4 == 0x4103e4 and number == 261:
                # The query makes a 16-byte frame beneath the original launch SP.
                sp = _sp + 16
                argc, envc, expected = expected_stack_top(pid, sp)
            if pc - 4 == 0x410578 and number == 261:
                selected = ptrace(PTRACE_PEEKDATA, pid, 0x4600a8)
                argv = ptrace(PTRACE_PEEKDATA, pid, 0x460050)
                envp = ptrace(PTRACE_PEEKDATA, pid, 0x460058)
                assert ptrace(PTRACE_PEEKDATA, pid, 0x460060) == envp + 8 * (envc + 1)
                tls = tls_pointer(pid)
                for address in range(tls - 64, tls + 80, 8):
                    assert ptrace(PTRACE_PEEKDATA, pid, address) == 0, hex(address)
        elif op == PTRACE_SYSCALL_INFO_EXIT:
            result, is_error = struct.unpack_from("=qB", info, 24)
            if pc - 4 == 0x4103e4 and pending == 261:
                assert result == 0 and not is_error, (result, is_error)
            pending = None
        else:
            raise ValueError(f"unexpected syscall trace operation {op}")


sys.exit(trace(*sys.argv[1:4], sys.argv[4] == "populated"))
