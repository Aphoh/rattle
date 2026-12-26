# The AArch64 processor for the shared backend proof

The backend proof does not know which processor runs the program. It uses a small virtual machine of about 43 instructions, [`Machine.antt`](../x86/assembler/specs/Machine.antt). A processor joins the proof through one statement, `Follows chip isa` in [`Follows.antt`](../x86/assembler/specs/Follows.antt). The statement says that the processor does what the virtual machine says.

An operating system joins the proof through a second statement, `Platform` in [`Platform.antt`](../runtime/theory/specs/Platform.antt).

This folder has both statements for AArch64 Linux. No file here names a program, an address of a program, or an ELF hash. So a new program needs no AArch64 proof.

| Part | What it proves |
|---|---|
| `floats/` | The float arithmetic of the AArch64 model is that of `RattleIeee`. |
| `chip/` | `follows_a64 : Follows a64_chip a64`. Each virtual instruction with a spelling does its work on the AArch64 model. |
| `linux/` | The runtime's theorem for AArch64 Linux: the start, the system calls and the traps. |
| [`linux/specs/Executable.antt`](linux/specs/Executable.antt) | The meaning of an AArch64 executable that has a claim |
| [`compiled/`](compiled/specs/Lib.antt) | The end theorem of the compiler: what is proved of the MIR holds of the AArch64 executable |
| [`../../../bootstrap/isa/a64/`](../../../bootstrap/isa/a64) | The small backend for AArch64, and its end theorem |

## Compile a program

Give the program `target = "aarch64-linux"` in its `rattle_binary`, or give `--target aarch64-linux` to `rattle verdict`. The proofs are the same for both processors, and no file of the program changes.

- Only a verdict takes the option, because an unproved build links objects for x86-64.
- The program can have no foreign code, and no `asm fn` that runs its machine code. An `asm fn` for AVX-512 runs its ordinary body.
- With `-O3`, all the passes on MIR run. The [optimizing generator](#the-optimizing-generator) then compiles each function. If it has no code for a function, the baseline generator compiles that function, and `--notes` names it.

`aarch64_too = True` in a `program_test` adds a verdict test for AArch64. It also adds tests that run the program, which run only when you name them.

### The generators

The compiler has three code generators. Each one has a proof for the processors in this table.

| Generator | Used for | x86-64 | AArch64 |
|---|---|---|---|
| Quick | A dev build | Yes | No. The baseline generator takes its place. |
| Baseline | `--baseline`, and each function that another generator refuses | Yes | Yes |
| Optimizing | `-O3` | Yes | Yes |

In the program tests with `-O3`, the optimizing generator refuses 37 functions for AArch64. It refuses 34 of them for x86-64 too, for the same reason. The other 3 are very large functions in tests of floats.

This table shows the speed on NVIDIA Grace of the `faster` variant of [`examples/zlib`](../../../examples/zlib), with one thread and 23 MB of text. Each time is the median of 7 runs. Both columns use the passes of `-O3`.

| Program | Baseline generator | Optimizing generator |
|---|---|---|
| `compress` | 16.75 s | 1.17 s |
| `decompress` | 1.17 s | 0.087 s |

## Compile a program with the small backend

The small backend needs no compiler that was built before. Set `ISA=a64`. The scripts are the same as for x86-64.

- [`stage0.sh`](../../../reference/stage0/README.md) compiles a program from its source. No contract is proved.
- [`recheck.sh`](../../../bootstrap/recheck/README.md) makes an executable that keeps the claim of a proved program.

Three programs have a claim, a proof and code for each function: `cat`, and lean-zip's `compress` and `decompress`. No file of them is about AArch64.

The claim, the program proof and the MIR are the same for both processors. The MIR has the target `x86_64` for both.

## The instructions

[`Arm64.antt`](../x86/assembler/specs/Arm64.antt) has one table, from each virtual instruction to its AArch64 words. The chip proof covers every instruction.

[`encode_a64.rt`](../x86/assembler/src/encode_a64.rt) writes these words, and it has a proof too. The compiler's assembler calls it, as [The assembler](#the-assembler) says.

The small backend does not compile every operation of the MIR. It has the same limits on both processors:

- It compiles an operation on a vector of integers as one operation for each element.
- It has no code for arithmetic on a vector of floats.
- It has no code for a square root, for `mul_add`, for rounding to a whole number, or for a float remainder.
- It has no code for `as` between two float types, or from a float to an integer. `f64::from` has code.

A function that needs such an operation overflows when the program calls it, and the theorem permits this. `assemble.sh` lists these functions in the file `stubs`.

## The compiler's crates

Three crates of the compiler serve both processors, and the processor is a value in each of them.

| Crate | How it takes the processor |
|---|---|
| [assembler](../x86/assembler) | `Assembler::new(isa)` |
| [linker](../link) | `link::link(isa, …)` |
| [runtime](../runtime) | `runtime::object(isa, …)` |

The [baseline generator](../codegen/baseline) also takes the processor as a value. So do the crates that build a program, through `build_for` in [`build`](../build/src/anywhere.rt). The optimizing generator has a last part for each processor.

### The build

Each pass on MIR proves one statement that names no processor: [`Refines`](../passes/common/executable/specs/Refines.antt). It says that the new MIR does only what the old MIR allows. `build_for` ensures [`IsBuiltOn`](../passes/common/executable/specs/Built.antt), which holds for any processor. `compiled/` is the only place where this meets the facts about AArch64 Linux.

### The assembler

The [assembler crate](../x86/assembler) serves both processors. The processor is a value: `Assembler::new(Isa::A64)` makes an assembler for AArch64. Its contracts are the same for both. They say that the finished code meets a fragment on the processor of the assembler.

- `encode_a64.rt` writes the words of `Arm64.antt` for each instruction. Its contract says that the bytes are equal to that table.
- `AddsAtMost` counts units of eight bytes. So the size limits in the contracts of its callers hold for both processors.
- `jump_bytes` gives the size of a jump, which a jump table needs.

### The runtime

Each routine has one source and one proof for both processors. [`Processor.antt`](../runtime/specs/Processor.antt) and `processor.rt` hold the only differences:

- the number of each system call
- the bytes of a trap
- the use of the vDSO for the clock, which only x86-64 has here
- the reuse of the stack of a thread that ended, which only x86-64 has here

A routine reads the processor from the loaded image, through `WithIsa` in [`Assembler.antt`](../x86/assembler/specs/Assembler.antt). The small backend uses the same definitions.

`linked_a64_test` in [`runtime/tests`](../runtime/tests) links a program for AArch64 with pages, a thread, a futex and thread locals. It runs the program on an AArch64 machine, or if `qemu-aarch64-static` is on `PATH`. Otherwise it only reads the processor from the header of the file.

## The optimizing generator

The [optimizing generator](../codegen/optimizing) selects x86-64 operations and gives them registers. This is the same for both processors. For AArch64, a last part writes AArch64 instructions for each operation, and five crates here hold it:

| Crate | What it does or proves |
|---|---|
| `inst/` | The AArch64 instructions that the generator writes, and their words |
| `steps/` | What each word does on the AArch64 model |
| `spell/` | The instructions for each x86-64 operation: `spell` in `spell/src/spell.rt`, and its specification in `spell/specs/Spelling.antt` |
| `spelled/` | The proof that these instructions do the work of the operation: `spells` in `spelled/specs/Theorem.antt` |
| `emit/`, `lines/` | The code of a whole function, and its proof |

`spell` returns `None` for an operation that it does not support. The baseline generator then compiles the function. These operations have no code now:

- `Pdep` and `Pext`, which no program test needs
- `Swap` on 8 or 16 bits
- `Adc` and `Sbb` on 8 or 16 bits, if the program reads their flags
- an operation whose flags the program reads, if AArch64 cannot give them

### Flags

`Stance` in `spell/src/lib.rt` says what the AArch64 flags mean at a point of the code. For example, `Taken` means that the carry is the opposite of a borrow, and `Result` means that only the zero flag and the sign are known. `test_of` gives the AArch64 condition for an x86-64 condition, or `None`.

A sum takes a carry, and a difference takes a borrow. If the flags hold the opposite, two instructions turn the carry first (`turned` in `Spelling.antt`).

Nothing is known of the flags at a label. So `optimize` in [`pipeline`](../codegen/optimizing/pipeline/src/lib.rt) changes two options for AArch64:

- `flags_cross` is off: each block sets the flags that it reads.
- `shares_tails` is off: the common last lines of blocks stay in each block. The code is a little larger.

### Vectors

A 128-bit x86-64 vector `xmm n` is `v n`. The high half of `ymm n` is `v (16 + n)`. Most operations on lanes use the general registers, 64 bits at a time. This is slower than NEON, but one proof covers each operation for all sizes of a lane.

### Add an operation

1. Write the instructions in `spell/src`, and the same list in `spell/specs/Spelling.antt`.
2. Prove in `spelled/specs` that the list does what `meaning` says of the operation.
3. Add the clause to `spelled/specs/Theorem.antt`.

## Floats

`floats/` proves that the float arithmetic of the AArch64 model is the arithmetic of `RattleIeee`. `chip/specs/Floats.antt`, `Maths.antt` and `Truncation.antt` use this proof for the instructions.

| Virtual instruction | AArch64 words |
|---|---|
| `Float` | `fadd`, `fsub`, `fmul`, `fdiv`, `fsqrt`, `frintn`, `frintp`, `frintm` or `frintz` |
| `MulAdd` | `fmadd`, with one rounding |
| `Ucomis` | `fcmp`, then `fccmp` |
| `FloatToFloat` | `fcvt` |
| `IntToFloat` | `scvtf` |
| `FloatToInt` | `fcvtzs` and nine more words |

- After `Ucomis`, only the unsigned conditions and the parity conditions have a meaning. This is true on both processors.
- x86-64 gives 2^63 for a NaN and for a number that does not fit. `fcvtzs` gives other numbers, and the nine words correct them.
- The virtual machine permits any NaN as a NaN result, because the two processors give different ones.

## Add one more instruction

1. If the AArch64 instruction is new, add its effect as a `Gives` fact and its result as a number to `chip/specs/Computing.antt`.
2. Add its words to the table in `Arm64.antt`.
3. Prove that the words do the work, as `chip/specs/Alu.antt` does for `Alu`.
4. Add the case to `chip/specs/Whole.antt`.
5. Add a word from an assembler to `chip/specs/WordTest.antt`.

AArch64 sets its carry after a subtraction when x86-64 clears it. `HasFlags` in `chip/specs/Chip.antt` keeps the AArch64 rule, so `Add` inverts its carry with two more instructions.

The spellings are simple and not yet short. For example, `ShiftImm` puts its count in `x16` first. `Popcnt` takes 24 words, because the AArch64 model has no `cnt`. A shorter spelling changes only its own proof.

## Register use

| Virtual machine | AArch64 |
|---|---|
| The 16 registers, by number | `x0` to `x15` |
| `Rsp` | `x4`. The hardware `sp` must have alignment, and `Rsp` has no such rule. |
| The 8 float registers, by number | The low halves of `v0` to `v7` |
| The wide register | `v30` and `v31` |
| Scratch for the wide register | `v28` and `v29` |
| Scratch | `x16` for constants and offsets, `x17` for addresses and for an operand from memory, `x30` for the count of a long division |

## Atomics

The processor must have the Large System Extensions (LSE) of ARMv8.1. The spellings are `LDAR`, `SWPAL`, `LDADDAL` and `CASAL`. They acquire and release, because each Rattle atomic is sequentially consistent.

The model runs one instruction at a time. The machine of `refinement/threads` adds the memory order between threads. It has these behaviors of AArch64:

- **Plain stores.** They wait in a buffer and can reach memory out of order.
- **Plain loads.** They can find a value that another thread already replaced. An atomic load ends this for the older values of its thread.
- **A `CASAL` that fails.** It is only a load that acquires. It does not wait for the plain stores before it.

It does not have all of them. These limits apply to a program with threads:

- **Late loads.** Arm lets a plain load take its value after a later store of the same thread. The machine runs each load before the instructions after it.
- **Old values.** A store leaves an old value that other threads can find. An atomic update, such as `CASAL`, does not.
- **The kernel.** A new thread, a futex wait and `sched_yield` see current memory. The machine assumes that Linux has the barriers for this.

A program with one thread does not depend on these limits.

## System calls

A program names the system calls of x86-64 Linux, on both processors. The runtime turns each into the call of AArch64 Linux with the same effect. The table is in `runtime/specs/Processor.antt`:

- **Numbers.** Each call has another number.
- **Older calls.** AArch64 has no `mkdir`, `open`, `rename`, `unlink`, `symlink`, `readlink`, `chmod`, `chown`, `pipe`, `dup2` and similar calls. The runtime makes the newer call, for example `mkdirat` with the working directory.
- **Calls that describe a file.** The runtime makes `newfstatat` for `stat` and `lstat`.
- **Flags of an open file.** `O_DIRECT`, `O_LARGEFILE`, `O_DIRECTORY` and `O_NOFOLLOW` have other bits. The runtime swaps the bits for `open`, `openat`, `pipe2` and `mq_open`.

The model of the kernel, `linux/specs/Kernel.antt`, reads each call back as the call of x86-64. `linux/specs/Meaning.antt` proves that this gives the call that the program made.

### Differences from x86-64 Linux

These calls give `ENOSYS`:

- `epoll_ctl`, `epoll_wait`, `epoll_pwait` and `epoll_pwait2`, because `struct epoll_event` has another layout.
- `openat2`, because its flags are in a struct.
- `poll`, `select`, `time`, `utime`, `utimes`, `futimesat`, `getdents` and `epoll_create`, because AArch64 has no call with the same arguments.

These calls give another answer:

- `dup2` gives `EINVAL` if both descriptors are the same.
- `fcntl_getfl` gives the four flags above with the bits of AArch64.
- `stat`, `lstat`, `fstat` and `newfstatat` give the `struct stat` of AArch64, which has 128 bytes and another order. This is the rule of the `libc` crate of Rust.
- `semctl_stat` gives the `struct semid_ds` of AArch64.

A program that uses `std` does not see the layout of `struct stat`. `std` calls `statx`, as Rust does, and that struct is the same on both processors. So `std` needs Linux 4.11 or newer, also on x86-64.

The proof is for a kernel with pages of 4 KiB and for addresses below 2^47.

## Pages of 64 KiB

Some AArch64 kernels have pages of 64 KiB. The linker starts the code and the variables on a border of 64 KiB, so such a kernel can load the file. The runtime gives Linux only lengths and lets Linux choose the addresses.

No theorem covers such a kernel. The kernel model is the x86 model, and its page size is the constant `pageBytes`.

## Check the proof

Put `antt` on `PATH`. Then run this command from any folder:

```sh
rattle/compiler/backend/arm64/check.sh
```

The script checks the shared theorem, and the end theorem of the small backend for both processors.

The folders here are also Bazel libraries. This command checks the end theorem of the compiler for AArch64 Linux:

```sh
bazel test //compiler/backend/arm64/...
```
