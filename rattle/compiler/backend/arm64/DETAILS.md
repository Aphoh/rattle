# The AArch64 backend

[README.md](README.md) says what this folder has, and how to use it. This file has the design.

## The instructions

[`Arm64.antt`](../x86/assembler/specs/Arm64.antt) has one table, from each virtual instruction to its AArch64 words. The chip proof covers each instruction. [`encode_a64.rt`](../x86/assembler/src/encode_a64.rt) writes these words, and its contract says that the bytes are equal to that table.

The small backend does not compile each operation of the MIR. [What it leaves out](../../../bootstrap/BACKEND.md#what-it-leaves-out) is the same for both processors.

## The crates of both processors

Three crates of the compiler serve both processors. The processor is a value in each of them.

| Crate | How it takes the processor |
|---|---|
| [assembler](../x86/assembler) | `Assembler::new(isa)` |
| [linker](../link) | `link::link(isa, …)` |
| [runtime](../runtime) | `runtime::object(isa, …)` |

The [baseline generator](../codegen/baseline) also takes the processor as a value. So do the crates that build a program, through `build_for` in [`build`](../build/src/anywhere.rt). The optimizing generator has a last part for each processor.

### The build

Each pass on MIR proves one statement that names no processor: [`Refines`](../passes/common/executable/specs/Refines.antt). It says that the new MIR does only what the old MIR allows. `build_for` ensures [`IsBuiltOn`](../passes/common/executable/specs/Built.antt), which holds for any processor. `compiled/` is the only place where this meets the facts about AArch64 Linux.

### The assembler

`Assembler::new(Isa::A64)` makes an assembler for AArch64. Its contracts are the same for both processors. They say that the finished code meets a fragment on the processor of the assembler.

- `AddsAtMost` counts units of eight bytes. So the size limits in the contracts of its callers hold for both processors.
- `jump_bytes` gives the size of a jump, which a jump table needs.

### The runtime

Each routine has one source and one proof for both processors. [`Processor.antt`](../runtime/specs/Processor.antt) and `processor.rt` hold the only differences:

- the number of each system call
- the bytes of a trap
- the use of the vDSO for the clock, which only x86-64 has here
- the reuse of the stack of a thread that ended, which only x86-64 has here

A routine reads the processor from the loaded image, through `WithIsa` in [`Assembler.antt`](../x86/assembler/specs/Assembler.antt). The small backend uses the same definitions.

One rule makes `realloc` slower on AArch64. The runtime does not ask Linux to move a block that starts above the stack pointer and above 2^47 - 8192 - `new_size` ([`pages.rt`](../runtime/src/pages.rt)). The heap then copies the block. AArch64 Linux usually gives memory above 2^47. So this occurs in a spawned thread, for a block above its stack.

`linked_a64_test` in [`runtime/tests`](../runtime/tests) links a program for AArch64 with pages, a thread, a futex and thread locals, and runs it. The test needs an AArch64 machine, or an emulator that `--test_env=RATTLE_EMULATOR=...` names. It runs only when you name it. Without one of the two, it fails. `linked_a64_header_test` only reads the processor from the header of the file.

## The optimizing generator

The [optimizing generator](../codegen/optimizing) selects x86-64 operations and gives them registers. This is the same for both processors. For AArch64, a last part writes AArch64 instructions for each operation:

| Crate | What it does or proves |
|---|---|
| `inst/` | The AArch64 instructions that the generator writes, and their words |
| `steps/` | What each word does on the AArch64 model |
| `spell/` | The instructions for each x86-64 operation: `spell` in `spell/src/spell.rt`, and its specification in `spell/specs/Spelling.antt` |
| `spelled/` | The proof that these instructions do the work of the operation: `spells` in `spelled/lemmas/Theorem.antt` |
| `emit/`, `lines/` | The code of a whole function, and its proof |

`spell` returns `None` for an operation that it does not support. The baseline generator then compiles the function. These operations have no code:

- `Pdep` and `Pext`
- `Swap` on 8 or 16 bits
- `Adc` and `Sbb` on 8 or 16 bits, if the program reads their flags
- an operation whose flags the program reads, if AArch64 cannot give them

### Flags

`Stance` in `spell/src/lib.rt` says what the AArch64 flags mean at a point of the code. For example, `Taken` means that the carry is the opposite of a borrow. `Result` means that only the zero flag and the sign are known. `test_of` gives the AArch64 condition for an x86-64 condition, or `None`.

A sum takes a carry, and a difference takes a borrow. If the flags hold the opposite, two instructions turn the carry first (`turned` in `Spelling/Scalar.antt`).

Nothing is known of the flags at a label. So `optimize` in [`pipeline`](../codegen/optimizing/pipeline/src/lib.rt) changes two options for AArch64:

- `flags_cross` is off: each block sets the flags that it reads.
- `shares_tails` is off: the common last lines of blocks stay in each block. The code is a little larger.

### Vectors

A 128-bit x86-64 vector `xmm n` is `v n`. The high half of `ymm n` is `v (16 + n)`. Most operations on lanes use the general registers, 64 bits at a time. This is slower than NEON, but one proof covers each operation for all sizes of a lane.

### Add an operation

1. Write the instructions in `spell/src`, and the same list in `spell/specs/Spelling.antt` or its parts in `spell/specs/Spelling/`.
2. Prove in `spelled/lemmas` that the list does what `meaning` says of the operation.
3. Add the clause to `spelled/lemmas/Theorem.antt`.

## Floats

`floats/` proves that the float arithmetic of the AArch64 model is the arithmetic of `RattleIeee`. `chip/lemmas/Floats.antt`, `Maths.antt` and `Truncation.antt` use this proof for the instructions.

| Virtual instruction | AArch64 words |
|---|---|
| `Float` | `fadd`, `fsub`, `fmul`, `fdiv`, `fsqrt`, `frintn`, `frintp`, `frintm` or `frintz` |
| `MulAdd` | `fmadd`, which rounds one time |
| `Ucomis` | `fcmp`, then `fccmp` |
| `FloatToFloat` | `fcvt` |
| `IntToFloat` | `scvtf` |
| `FloatToInt` | `fcvtzs` and nine more words |

- After `Ucomis`, only the unsigned conditions and the parity conditions have a meaning. This is true on both processors.
- x86-64 gives 2^63 for a NaN and for a number that does not fit. `fcvtzs` gives other numbers, and the nine words correct them.
- The virtual machine permits any NaN as a NaN result, because the two processors give different ones.

## Add one more instruction

1. If the AArch64 instruction is new, add its effect as a `Gives` fact and its result as a number to `chip/lemmas/Computing.antt`.
2. Add its words to the table in `Arm64.antt`.
3. Prove that the words do the work, as `chip/lemmas/Alu.antt` does for `Alu`.
4. Add the case to `chip/lemmas/Whole.antt`.
5. Add a word from an assembler to `chip/lemmas/WordTest.antt`.

AArch64 sets its carry after a subtraction when x86-64 clears it. `HasFlags` in `chip/specs/Chip.antt` keeps the AArch64 rule, so `Add` inverts its carry with two more instructions.

The spellings are simple, but not short. For example, `ShiftImm` puts its count in `x16` first. `Popcnt` takes 24 words, because the AArch64 model has no `cnt`. A shorter spelling changes only its own proof.

## Register use

| Virtual machine | AArch64 |
|---|---|
| The 16 registers, by number | `x0` to `x15` |
| `Rsp` | `x4`. The hardware `sp` must have alignment, and `Rsp` has no such rule. |
| The 8 float registers, by number | The low halves of `v0` to `v7` |
| The wide register | `v30` and `v31` |
| Scratch for the wide register | `v28` and `v29` |
| Scratch | `x16` for constants and offsets, `x17` for addresses and for an operand from memory, `x30` for the count of a long division |
| Registers of the program during a system call | `x19` to `x22`. Linux keeps them. |

## Atomics and memory order

An atomic load is `LDAR`. A release store is `STLR` from the optimizing generator, and `SWPAL` from the others. A `SeqCst` store is `SWPAL` from all generators. An atomic update is `SWPAL`, `LDADDAL` or `CASAL`. So an atomic is never weaker than its source. Arm keeps an `STLR` before a later `LDAR` of the same thread. The last three need the Large System Extensions (LSE).

The model of the processor runs one instruction at a time. The machine of [`refinement/threads`](../refinement/threads/src/Machine.antt) adds the memory order between threads. It has these behaviors of AArch64:

- **Plain stores.** They wait in a buffer and can reach memory out of order.
- **Plain loads.** They can find a value that another thread already replaced, with a plain store or with an atomic update. An atomic access that acquires ends this for the older values of its thread.
- **A `CASAL` that fails.** It is only a load that acquires. It does not wait for the plain stores before it.
- **An `STLR`.** It is a store in the buffer, not an update. It reaches memory after all older stores of its thread. A later plain load can find a value from before the `STLR` is in memory. A later `LDAR` can do this too, although Arm does not permit it. So the machine has more results than Arm there, which is safe.
- **An update without a result.** Arm drops the acquire order if the target register is `xzr`. The model does not accept this form as an atomic update.

The machine does not have late loads. Arm lets a plain load take its value after a later plain store of the same thread. The load can also pass a later `LDAR`, or a later `CASAL` that fails.

A late load is visible only if another thread uses the same byte at that time. The theorem proves that this does not occur. While a plain access is in progress, no other thread can change the byte. If the access writes, no other thread can read the byte. `IsApart` in [`Runs.antt`](../refinement/threads/src/Runs.antt) states this for each state of the machine.

One step is not a proof. It is that a program without such a race has no more results on Arm than on the machine. [A comparison with the model of Arm](EVIDENCE.md#the-memory-order) tests it.

The theorem assumes these facts for a program with threads:

- **System calls.** A plain load is complete before a later system call of its thread starts.
- **The start of a thread.** No thread can still find an old value after `clone` returns. Linux has the barriers for the two threads concerned, but not for the others.
- **A call that Linux rejects.** A `munmap` that fails still has its barrier, although Linux has none if it rejects the range immediately. A futex wait gives Linux no address or timeout that it rejects.

A program with one thread does not depend on these facts.

## System calls

A program names the system calls of x86-64 Linux, on both processors. The runtime turns each into the call of AArch64 Linux with the same effect. The table is in [`Processor.antt`](../runtime/specs/Processor.antt):

- **Numbers.** Each call has another number.
- **Older calls.** AArch64 has no `mkdir`, `open`, `rename`, `unlink`, `symlink`, `readlink`, `chmod`, `chown`, `pipe`, `dup2` and similar calls. The runtime makes the newer call, for example `mkdirat` with the working directory.
- **Calls that describe a file.** The runtime makes `newfstatat` for `stat` and `lstat`.
- **Flags of an open file.** `O_DIRECT`, `O_LARGEFILE`, `O_DIRECTORY` and `O_NOFOLLOW` have other bits. The runtime swaps the bits for `open`, `openat`, `pipe2` and `mq_open`.

The model of the kernel, [`Kernel.antt`](linux/specs/Kernel.antt), reads each call back as the call of x86-64. [`Meaning.antt`](linux/specs/Meaning.antt) states that this gives the call that the program made, and [`lemmas/Meaning.antt`](linux/lemmas/Meaning.antt) proves it.

[The calls with another struct](README.md#differences-from-x86-64-linux) are separate calls in the call table and the kernel model, for example `a64_epoll_ctl_add`. They have the numbers 400 to 403, which x86-64 Linux does not use. The runtime turns each into the number of AArch64. A program for x86-64 that makes one gets no verdict.

## The statements about an executable

The end theorems are for kernels with user addresses of 48 bits:

- On the thread machine: `IsCompiledFromAt (2 ^ 48)` and `MeetsClaimAt (2 ^ 48)` in [`Theorem.antt`](compiled/specs/Theorem.antt).
- On the detailed model of Linux: `MeetsClaimInDetail` in the same file.
- For the small backend: `pieces_are_compiled` and `pieces_meet_claim`, on the thread machine.

`is_compiled` in [`lemmas/Theorem.antt`](compiled/lemmas/Theorem.antt) gives `IsCompiledFromAt (2 ^ 48)` from one premise, `IsClosedAt (2 ^ 48)`. This is the premise of the x86-64 theorem, with a limit of 2^48. The limit matters for each pointer in a static that is an address plus an offset. The sum must not wrap past 2^64, wherever user space can hold the static. `meets_claim` does not have this premise, because the proof gets it from a verified program.

The start conditions of these theorems are `IsStartImage limit` in [`Loading.antt`](../link/specs/Loading.antt). They assume pages of 4 KiB. Only the field `low` names the limit. So a process with a lower limit also meets the start conditions for 2^48.

If no process can meet these conditions, the theorems are empty. These tests show that one can:

- `it_starts_at_48_bits` in [`Addresses48.antt`](linux/tests/lemmas/Addresses48.antt) gives a process with 48-bit addresses and pages of 4 KiB that meets the start conditions. The stack of this process is in the last page of user space.
- `meets_claim` in [`Closed.antt`](linux/tests/closed/lemmas/Closed.antt) is the theorem on the detailed model with no premise, for one verified program and one file. The file is not compiled from the program. It gives up at its first instruction, and the claim permits that. So the test shows only that all premises can hold together.

[`Executable.antt`](linux/specs/Executable.antt) uses `IsExecutableOn`, which is in [`runtime/theory/specs/Lemmas`](../runtime/theory/specs/Lemmas/Executable.antt).

## The detailed model of Linux

The compiler's proof uses the thread machine and a short list of facts about the kernel, [`Kernel.antt`](linux/specs/Kernel.antt). A second proof connects them to a detailed model of a process, [`Machine.antt`](linux/specs/Machine.antt). That model has pages, signals, futexes, files and all system calls that the x86-64 model has.

The kernel in it is the kernel model of x86-64. The end of user space is a value of the boot, `taskPages`. x86-64 sets 2^35 - 1 pages, and AArch64 sets 2^36 (`a64_boot`). So AArch64 includes [the last page](README.md#the-last-page) of user space. `Machine.antt` adds the processor: the steps in user mode, the entry to the kernel, the return, and the order of loads and stores. A page fault or an interrupt can stop an instruction at any point.

`runs_when_started` in [`Whole.antt`](linux/lemmas/Whole.antt) is the result for each process that meets the start conditions. `runs_well_when_started` adds the claim of a verified program. `meets_claim_in_detail` is the same result for a file that the compiler builds. It also says that memory holds each byte of the code that the machine runs (`IsInMemory`). [`Runs.antt`](linux/specs/Runs.antt) says what `runs_when_started` means:

| Field | What it says of a process |
|---|---|
| `is_defined` | Each thread is at a system call, at a trap, or at an instruction that can run |
| `code_is_unchanged` | Memory keeps the code of the file |
| `waits_for_return` | No thread uses new memory before the call that gives it returns |
| `follows_table` | The trace agrees with a table of file descriptors |
| `runs_no_handler` | No signal has a handler. Each one has its default action or is ignored |
| `is_explained` | The process shows only what the source permits |
| `is_allowed` | If the scheduler is fair and no signal kills the process, it does what the source does. This includes that it continues or ends |

The detailed model does not have these behaviors of a real machine:

- A plain load that finds a value from before the last step of the kernel. The kernel step can be that of any thread. The thread machine permits such loads.
- A late store of the word that the kernel clears when a thread ends. The pieces of all other kernel stores can land in any order.
- A signal handler and its frame.

Rattle has no signal handlers, and `runs_no_handler` proves that no process of the theorem has one. The kernel model builds a signal frame only for a handler. For this reason, these differences from AArch64 have no effect:

- The frame of the model is that of x86-64.
- A `udf` or `brk` gives the kernel the trap number of x86-64.
- The stack does not grow for the frame of a `SIGILL` or `SIGTRAP` handler.

The seccomp filter in the theorem gets the numbers and arguments of x86-64, not those of AArch64.

[`linux/tests`](linux/tests/lemmas) runs a file of 151 bytes in this model. The program writes 3 bytes and exits with the number that `write` returned in `x0`. The tests prove these facts:

- `it_runs` in `Run.antt`: the text goes out, and the process exits with 3.
- `it_starts` in `Starts.antt`: the loader of the model, on `as_x86` of the file, meets each condition of `runs_when_started` on the start.
- `recalls_old` in `Memory.antt`: after a store of another thread, a load can still find the old value.
- `string_copy` in `Memory.antt`: the stores of a kernel copy can all be stores that land in any order.
