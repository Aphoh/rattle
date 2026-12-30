# AArch64 Linux

Rattle makes proved executables for AArch64 Linux, also with `-O3`. This folder has what the [backend's proof](../refinement/README.md) needs for this processor, and the AArch64 code of the optimizing generator.

- [DETAILS.md](DETAILS.md) has the design.
- [EVIDENCE.md](EVIDENCE.md) says how the models of the processor and of Linux are tested.
- [The threat model](../../../docs/THREAT_MODEL_DETAILS.md#the-machine-for-aarch64) says what a verdict assumes.

## Compile a program

Give the program `target = "aarch64-linux"` in its `rattle_binary`, or give `--target aarch64-linux` to `rattle verdict`. Rattle then compiles and proves each crate below the program for AArch64 too.

Put code that only one processor can use under `#[cfg(target_arch = "aarch64")]` or `#[cfg(target_arch = "x86_64")]`, as in Rust. [Some system calls differ](#differences-from-x86-64-linux).

- Only a verdict takes the option, because an unproved build links objects for x86-64.
- A program with foreign code, or with an `asm fn` that runs its machine code, does not build.
- An `asm fn` for AVX-512 runs its ordinary body.
- With `-O3`, all the passes on MIR run. The optimizing generator then compiles each function. If it has no code for a function, the baseline generator compiles that function, and `--notes` names it.

In a `program_test`, `aarch64_too = True` adds verdict tests for AArch64. It also adds tests that run the program, which run only if you name them. [EVIDENCE.md](EVIDENCE.md#program-tests) has a command for all program tests.

### The generators

| Generator | Used for | x86-64 | AArch64 |
|---|---|---|---|
| Quick | A dev build | Yes | No. The baseline generator takes its place. |
| Baseline | `--baseline`, and each function that another generator refuses | Yes | Yes |
| Optimizing | `-O3` | Yes | Yes |

### The small backend

The [small backend](../../../bootstrap/BACKEND.md) needs no Rattle compiler. Set `ISA=a64`, and use the scripts of x86-64:

- [`stage0.sh`](../../../reference/stage0/README.md) compiles a program from its source. It proves no contract.
- [`recheck.sh`](../../../bootstrap/recheck/README.md) makes an executable that keeps the claim of a proved program.

`cat`, and the `compress` and `decompress` programs of lean-zip, have a claim, a proof and code for each function. No file of them is about AArch64. The claim, the program proof and the MIR are the same for both processors, and the MIR has the target `x86_64`. A call that AArch64 lacks gives `ENOSYS` here.

## How the parts fit

The backend's proof does not know which processor runs the program. It uses a [virtual machine](../assembler/specs/Machine.antt) of about 43 instructions. A processor joins the proof through one statement, `Follows chip isa` in [`Follows.antt`](../assembler/specs/Follows.antt). The statement says that the processor does what the virtual machine says. An operating system joins through a second statement, [`Platform`](../runtime/theory/specs/Lemmas/Platform.antt).

This folder has both statements for AArch64 Linux. No file here names a program, an address in a program or a hash of an executable. So a new program needs no AArch64 proof.

| Part | Contents |
|---|---|
| `model/` | The mount of the [AArch64 model](../../../../arm64-model/README.md) |
| `floats/` | The proof that the float arithmetic of the model is that of `RattleIeee` |
| `chip/` | `follows_a64 : Follows a64_chip a64` |
| `linux/` | The runtime's theorem for AArch64 Linux: the start, the system calls and the traps |
| [`linux/specs/Executable.antt`](linux/specs/Executable.antt) | What an AArch64 executable with a claim means |
| [`linux/lemmas/Whole.antt`](linux/lemmas/Whole.antt) | A process on the [detailed model of Linux](DETAILS.md#the-detailed-model-of-linux) does what the source does |
| [`compiled/`](compiled/specs/Theorem.antt) | The end theorem of the compiler: what is proved of the MIR holds of the AArch64 executable |
| `inst/`, `steps/`, `spell/`, `spelled/`, `emit/`, `lines/` | The [optimizing generator](DETAILS.md#the-optimizing-generator) |
| [`bootstrap/isa/a64/`](../../../bootstrap/isa/a64) | The small backend for AArch64, and its end theorem |

## Differences from x86-64 Linux

A program names the system calls of x86-64 Linux, on both processors. The runtime makes the call of AArch64 Linux with the same effect, as [DETAILS.md](DETAILS.md#system-calls) says.

AArch64 has no call with the same arguments as these: `poll`, `select`, `time`, `utime`, `utimes`, `futimesat`, `getdents`, `epoll_create` and `epoll_wait`. So `std::os::linux` does not have them on AArch64. A program that names one does not compile for AArch64. A program that makes one without `std` gets no verdict.

These calls have the same names, but another struct. A program must fill the struct of its processor, as in C:

- `epoll_ctl_add`, `epoll_ctl_mod`, `epoll_pwait` and `epoll_pwait2`: `struct epoll_event` has 16 bytes, and its data starts at byte 8. On x86-64 it has 12 bytes, and its data starts at byte 4.
- `openat2`: the flags `O_DIRECT`, `O_LARGEFILE`, `O_DIRECTORY` and `O_NOFOLLOW` have the bits of AArch64.

These calls give another answer:

- `dup2` gives `EINVAL` if both descriptors are the same.
- `fcntl_getfl` gives the four flags above with the bits of AArch64.
- `stat`, `lstat`, `fstat` and `newfstatat` give the `struct stat` of AArch64, which has 128 bytes and another order. The `libc` crate of Rust has the same rule.
- `semctl_stat` gives the `struct semid_ds` of AArch64.

A program that uses only `std` does not see the layout of `struct stat`. `std` calls `statx`, as Rust does, and that struct is the same on both processors. If Linux refuses `statx`, `std` calls `fstat`, `newfstatat` or `lstat`, and reads the layout of the processor.

### The last page

User space of a 48-bit kernel ends at 2^48. x86-64 Linux keeps the last page of its user space free, but AArch64 Linux does not. So an AArch64 process can use the page from 2^48 - 4096 to 2^48:

- Without address randomization, the stack ends at 2^48. `setarch -R`, a debugger such as `gdb`, and `kernel.randomize_va_space = 0` cause this.
- With address randomization, the stack also ends at 2^48 if its random offset is zero. With pages of 4 KiB, the source of Linux 6.18.60 gives 1 in 262,144 starts.
- `mmap` and `mremap` can return this page if the address space is almost full.

The theorems include these cases, so they make no assumption about this page:

- For AArch64, `user_end` of [`Processor.antt`](../refinement/function/src/Processor.antt) is 2^48 + 4096, one page past the end of user space. So a bound such as `end + 4096 ≤ user_end limit` permits memory up to 2^48.
- The [detailed model of Linux](DETAILS.md#the-detailed-model-of-linux) gives AArch64 2^36 pages (`a64_boot` in [`Platform.antt`](linux/specs/Platform.antt)).
- [`Addresses48.antt`](linux/tests/lemmas/Addresses48.antt) has a start image with the stack in the last page.

[A test on Linux 6.18](linux/conformance/README.md#the-last-page-and-the-top-of-the-stack) shows what the kernel does with this page.

## Limits

A theorem does not apply to a machine that breaks one of these limits.

- **The processor** must have the Large System Extensions (LSE) of ARMv8.1.
- **Addresses.** The end theorems are for kernels with user addresses of 48 bits.
- **Pages** must have 4 KiB. [Pages of 64 KiB](#pages-of-64-kib) are not covered.
- **Requests for memory.** The runtime refuses each request for more than 2^47 - 8192 bytes. `map_pages` then gives null, and `spawn` gives an error. AArch64 Linux can grant such a request, but the proof of the memory budget counts it as 0 bytes.
- **Threads.** The theorem assumes [facts about the memory order](DETAILS.md#atomics-and-memory-order).

### Pages of 64 KiB

Some AArch64 kernels have pages of 64 KiB. No theorem covers such a kernel, because the kernel model has the page size of x86-64. The linker starts the code and the variables at a multiple of 64 KiB, so such a kernel can load the file. The runtime gives Linux only lengths, and lets Linux choose the addresses.

The linker does not do this for an executable that takes about 2 GiB of memory or more. It adds these gaps only if the executable and its largest alignment stay below 2 GiB with them. So the gaps do not change which programs the linker accepts.

The [small backend](#the-small-backend) adds these gaps to each executable for AArch64. Its limit of 2 GiB includes them.

## Effect on x86-64

AArch64 shares the compiler, the linker, the runtime and `std` with x86-64. The code that the compiler makes for x86-64 is the same as without AArch64 support. [`compare.py`](../../../tools/compare-code/README.md) compares the code of two compilers. These differences between the processors are permanent:

- **Size check.** Only the runtime for AArch64 refuses a request for more than 2^47 - 8192 bytes before the system call. x86-64 Linux cannot grant such a request.
- **Gaps.** Only executables for AArch64 have the gaps for [pages of 64 KiB](#pages-of-64-kib).
- **Small backend.** Each executable has a routine for each system call in the table, also for calls that it does not use. So an x86-64 executable has routines for the six `a64_*` calls too. x86-64 Linux answers these calls with `ENOSYS`.

## Check the proof

Run these commands from `rattle/`:

```sh
bazel test //compiler:proved      # the proofs for both processors, but not the small backend's
compiler/backend/arm64/check.sh   # the theorem of the small backend for AArch64
```

`check.sh` needs `antt` on `PATH`, Bash 4 and GNU tools.
