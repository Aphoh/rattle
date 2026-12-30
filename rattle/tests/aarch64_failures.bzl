# SPDX-License-Identifier: Apache-2.0

"""The program tests for AArch64 that are known to fail, and why. `aarch64.sh` checks this list.

A key is a program for AArch64, as `//package:name.aarch64` or `//package:name.aarch64_o3`. `_both` takes
`//package:name` and gives both keys.
"""

def _both(failures):
    return {program + suffix: failures[program] for program in failures for suffix in [".aarch64", ".aarch64_o3"]}

_ASM = "it has x86-64 machine code in an `asm fn`"

# There is no executable: the compiler refuses the program, or there is no verdict.
UNBUILT = _both({
    "//tests/arrays/large:large": "`large::main` has too much code for a program of 2 GiB or more",
    "//tests/programs/allowing/machine_code:machine_code": _ASM,
    "//tests/programs/asm_identity:asm_identity": _ASM,
    "//tests/programs/assembly:assembly": _ASM,
    "//tests/programs/assembly/floats:floats.v3": _ASM,
    "//tests/programs/assembly/fma:fma": _ASM,
    "//tests/programs/assembly/instructions:instructions": _ASM,
    "//tests/programs/assembly/structs:structs": _ASM,
    "//tests/programs/cp:cp": "a refutation lays out `struct stat` as x86-64 does",
    "//tests/programs/levels/assembly:assembly": _ASM,
    "//tests/programs/linux/others:others": "it calls `select`, which AArch64 Linux does not have",
    "//tests/programs/linux/unclaimed:unclaimed": "it calls `poll`, which AArch64 Linux does not have",
})

_DUP3 = "qemu 7.2 refuses `dup3` if the upper half of the flags register is not zero"

_LIMIT = "the limit on address space also counts the memory of qemu"

# The run fails under `qemu-aarch64` 7.2, and passes on an AArch64 machine.
FAILING_UNDER_QEMU = _both({
    "//tests/buffer_lists/offsets:offsets": "qemu 7.2 does not have `preadv2`",
    "//tests/library/formatting:failed_impl": _DUP3,
    "//tests/library/formatting:failed_print": _DUP3,
    "//tests/library/io:failed_writes": _DUP3,
    "//tests/library/pointers/heap:reclaimed": _LIMIT,
    "//tests/library/pointers/heap:refused": _LIMIT,
    "//tests/library/pointers/heap:unclaimed": _LIMIT,
    "//tests/programs/per_target:per_target": "qemu 7.2 does not have `epoll_pwait2`",
})
