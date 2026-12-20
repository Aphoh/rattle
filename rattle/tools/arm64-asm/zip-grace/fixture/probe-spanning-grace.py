"""Exercise an eight-byte stack probe across 64 KiB pages on AArch64 Linux."""
import ctypes
import errno
import os
import platform
import resource

page = os.sysconf("SC_PAGESIZE")
assert platform.machine() == "aarch64"
assert page == 65536
print(f"{platform.machine()}, page size {page} bytes")

libc = ctypes.CDLL(None, use_errno=True)
libc.syscall.restype = ctypes.c_long


def stack_bounds():
    with open("/proc/self/maps", encoding="ascii") as maps:
        record = next(line for line in maps if line.rstrip().endswith("[stack]"))
    return tuple(int(address, 16) for address in record.split()[0].split("-"))


for name, distance in [("grown and original pages", 4), ("two grown pages", page + 4)]:
    old_start, end = stack_bounds()
    probe = old_start - distance
    base = probe // page * page
    soft, _ = resource.getrlimit(resource.RLIMIT_STACK)
    assert soft == resource.RLIM_INFINITY or end - base <= soft
    assert probe % page == page - 4

    rc = libc.syscall(
        ctypes.c_long(135), ctypes.c_int(3), ctypes.c_void_p(probe),
        ctypes.c_void_p(None), ctypes.c_size_t(8),
    )
    error = ctypes.get_errno()
    new_start, new_end = stack_bounds()
    print(f"{name}: probe={probe:#x} old={old_start:#x} new={new_start:#x}, rc={rc} errno={error}")
    assert (rc, error) == (-1, errno.EINVAL)
    assert new_start == base and new_end == end
