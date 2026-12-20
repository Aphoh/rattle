# ARM64 backend coverage

The checklist defines the cases we want to support on AArch64 Linux.
The initial goal is to run ordinary Rattle programs on NVIDIA Grace.
The current backend has two modes with different calling conventions.
Each row names the mode that it covers.

## Progress

**18 of 18 cases (100%) have a regression.** Each row counts once.
This percentage measures the checklist below. It does not measure the share of
all MIR that the backend can compile, or the share that has a formal proof.
A gap can have some code and still need a test for the full case.

A regression needs a test in the repo, a result from AArch64 hardware, and a
reference result. Rows tested on Modal arm64 (Neoverse V1, CPU part 0xd40, under gVisor, 4 KiB
pages) say so; the other rows were run on Grace. A reference can come from the MIR interpreter, independent code, or
an expected result written in the test. For an ELF-only case, the host checks
the file format and Grace runs the resulting file.

| ID | Status | Case | Evidence or next test |
|---|---|---|---|
| ARM-01 | Tested | Whole-program scalar arithmetic | [Arithmetic smoke test](tests/arith.rt) returns 42 after integer arithmetic and a loop. |
| ARM-02 | Tested | Whole-program branches and bit masks | [KV predicate](tests/kv.rt) agrees with the [shell oracle](tests/run.sh) on all 64 input states. |
| ARM-03 | Tested | Whole-program direct and indirect calls | [Call fixture](tests/whole.rt) runs both indirect call targets. |
| ARM-04 | Tested | Whole-program stack arguments and large values | [Call fixture](tests/whole.rt) passes a large copy, uses stack arguments, and returns a large result. |
| ARM-05 | Tested | Separate objects and archives | [Link tests](tests/link.sh) build separate objects and link an archive. [Native tests](tests/run.sh) run both forms. |
| ARM-06 | Tested | Separate-object integer AAPCS64 | [Assembly caller](tests/caller.s) calls a Rattle function. The [native suite](tests/run.sh) runs it. Floats between Rattle objects travel as their bits in integer registers, as in a whole program, and use the same float lowering: [app.rt](tests/app.rt) checks arithmetic, comparisons, negation and integer-to-float casts in [math.rt](tests/math.rt). |
| ARM-07 | Tested | Static ELF, PIE, and long calls in separate-object mode | [Link tests](tests/link.sh) check layout, relative relocations, veneers, and relocation overflow. The [native suite](tests/run.sh) runs the valid files. |
| ARM-08 | Tested | Whole-program startup and basic I/O | [Hello fixture](tests/hello.rt) prints the expected line. The [zlib tests](tests/zlib-run.sh) cover arguments and I/O errors in two programs. |
| ARM-09 | Tested | Whole-program zlib on 64 KiB pages | [Zlib tests](tests/zlib-run.sh) run both codecs at levels 0–10. [Interop tests](tests/zlib-interop.py) check streams with independent zlib. |
| ARM-10 | Tested | Whole-program integer widths and traps | The [integer program](tests/diff/ints.rt) prints wrapping, checked, overflowing, carrying and saturating arithmetic, shifts, rotates, division, comparisons and bit counts for every width up to 64 bits. Its 11,817 lines match the MIR interpreter. Six [trap programs](tests/diff) abort as the interpreter does. See [run-diff.sh](tests/run-diff.sh). Modal arm64. |
| ARM-11 | Tested | Whole-program memory and layouts | The [layout program](tests/diff/layouts.rt) prints sizes, field offsets, alignment, enum tags and niches, indexed writes, frame offsets beyond 4 KiB, and overlapping copies below and above 64 bytes. Its output matches the MIR interpreter. Both sides use the same layout engine, so the test checks how the backend uses a layout, not the layout itself. Modal arm64. |
| ARM-12 | Tested | Whole-program floating point and NEON | The [float program](tests/diff/floats.rt) prints the bits of Binary32 and Binary64 arithmetic, fused multiply-add, min/max, sign handling, rounding, square roots, comparisons, and casts to and from integers and between formats, over signed zeros, subnormals, extremes and infinities. NaNs go through `MaybeNan`. Its 1,692 lines match the MIR interpreter. The [lane program](tests/diff/lanes.rt) prints integer and float vectors in lane order: 128-bit groups use NEON (`add`, `sub`, bitwise ops, `cmeq`, `cmgt`/`cmhi`, `ushl`/`sshl`, `fadd`, `fsub`, `fmul`, `fdiv`, `fcmeq`, `fcmgt`), and other widths and operations take the scalar lane path. Its 16 lines match. The [decimal program](tests/diff/decimals.rt) prints Binary32 and Binary64 values with `{}`, `{:?}`, precision, width and exponent forms, through the standard library's 128-bit formatting, plus float `%` (an exact long division of the significands). Its 55 lines match. The [wide program](tests/diff/wides.rt) checks `u128` and `i128` arithmetic, shifts, division, comparisons, bit counts and casts in 349 lines. [wide_checks.rt](tests/diff/wide_checks.rt) checks their saturating, overflowing, checked and rotating arithmetic, min/max, byte swaps and bit reversal, and casts to and from `f32` and `f64`, and [diff.sh](tests/diff.sh) also runs the repo's [numbers](../../tests/dialect/numbers) and [wide](../../tests/language/wide) programs, whose float casts reach 128-bit limits, infinities and NaN. Modal arm64. |
| ARM-13 | Tested | Whole-program generic calls and dynamic traits | The [dispatch program](tests/diff/dispatch.rt) calls trait methods through `&dyn` and `Box<dyn>` (including a default method and a supertrait upcast), generic functions and generic trait impls, closures through `Fn` and `FnMut`, `dyn Any` downcasts, `dyn Debug`, and `Vec` sorting through the standard library. The backend emits a vtable per (trait, type) it reaches, calls through its slots, and opens witnesses (`WithWitness`) by comparing the table pointer against each candidate table. Its 17 lines match the MIR interpreter. Modal arm64. |
| ARM-14 | Tested | Whole-program foreign calls | The [ABI program](tests/ffi/abi.rt) calls [C](tests/ffi/abi.c) that gcc compiles for AAPCS64, and C calls the program's exported functions. Values include narrow and 128-bit integers, more than eight integer and float arguments, homogeneous float structs, small, odd-sized and large structs, slices, and function pointers in both directions. Each side checks the other's results against its own code. [ffi.sh](tests/ffi.sh) also links all nine of the repo's C-boundary tests, which check themselves: `called`, `callbacks`, `environment` (as `cleared` and `replaced`), `libc`, `transparent`, `two_words`, `values` and `wide_results`, and with `LARGE_VALUES=1` the manual `large_values`, which passes 2.2 GB aggregates by value and needs an unlimited stack and about 16 GiB; it passes under qemu, and Modal skips it because gVisor's main stack can't grow past 128 MiB. A call that C makes on a stack of its own, from a thread or coroutine that C started, borrows a stack of the default size for its duration, so Rattle code that C calls always runs on a stack with a limit; C's stack arguments are copied to it. A thread that C started gets its Rattle thread locals dropped as it ends, through a pthread key, and a later call, as from one of C's destructors, gets new ones. With C, `main` copies the arguments and environment, which libc may have changed, and threads start with `pthread_create`, so that libc's own per-thread state (such as `malloc`'s) exists in them. Imports and `extern "C" fn`s get adapters from the crossings that the front end records for every backend. The Rust boundary calls the shims that `rattle shims` writes, as on x86-64: [ffi.sh](tests/ffi.sh) has rustc build each test's shims and Rust code for `aarch64-unknown-linux-gnu` into a static library and runs the repo's [Rust tests](../../tests/ffi/rust) `rust` and `handles`. Modal arm64. |
| ARM-15 | Tested | Whole-program coroutine resume | The [coroutine program](tests/diff/coroutines.rt) polls `async fn`s and an `async` block that suspend in loops, branches and nested awaits, keeping integers, floats, strings and vectors across awaits. It also drops futures after one, two or three polls, and their locals' drops run in order. The backend rewrites each coroutine as a plain function with the same `resume` pass that the other backends use. Its 27 lines match the MIR interpreter. Modal arm64. |
| ARM-16 | Tested | Whole-program target and runtime | **TLS:** thread locals use AArch64's local-exec model. The runtime finds `PT_TLS` from the auxiliary vector and gives each thread a block at `tpidr_el0`; C's startup does it for the main thread when the program links C. **Stack limits:** as on x86-64, every function checks its frame against its thread's limit before writing it, and an overflow stops the program with SIGTRAP (`brk`), while a panic is SIGILL (`udf`). The main thread's limit comes from `RLIMIT_STACK`, and a spawned thread's from its stack. Code that C calls or returns to on a stack of C's own isn't checked. [diff.sh](tests/diff.sh) runs the [stack programs](../../tests/config) under the `ulimit -s` values of their x86-64 tests: in the main thread, a spawned thread and two deep threads, each overflows or finishes as on x86-64. **System calls:** every call that the x86-64 runtime allows (its table, `runtime::calls::CALLS`) and AArch64 Linux has goes to AArch64's number, from [numbers.rt](src/whole/numbers.rt), which [numbers.py](numbers.py) generates from the kernel's headers, with up to six arguments and `u32`s cleared above 32 bits. Calls that AArch64 lacks become the `*at` call or other call that does the same (`open` as `openat`, `rmdir` as `unlinkat`, `poll` as `ppoll`, ...). `struct stat` is rewritten as x86-64's for the standard library, and the open flags that differ (`O_DIRECTORY`, `O_NOFOLLOW`, `O_DIRECT`, `O_LARGEFILE`) are swapped. SIGPIPE is ignored, as on x86-64. `epoll`, `select` and the old time calls (`time`, `utime`, `utimes`, `futimesat`) are refused. [diff.sh](tests/diff.sh) runs 10 of the repo's io, net, process and time programs against the interpreter and 23 io, net and paths programs that the interpreter can't run against their x86-64 output, in a folder of their own. All of them pass on Modal arm64 (gVisor, 4 KiB pages), where gVisor reports SIGILL for both overflow and panic, except three that it skips there and that pass under qemu: gVisor has no IPv6 loopback address, other multicast options and wrong times before 1970. **Target constants:** `std::env::consts::ARCH` is `"aarch64"` in a `std` built with `RATTLE_TARGET_ARCH=aarch64`, as [rattle-aarch64](tests/rattle-aarch64) does; [target.rt](tests/diff/target.rt) checks the constants. The front end's `cfg(target_arch)` reads the same variable, so `rattle-aarch64` sets it for the crate that it builds too, and [target_arch.rs](tests/diff/target_arch.rs) checks it (only a `.rs` file may use that condition). A main thread with an unlimited `RLIMIT_STACK` may grow as far as the machine's memory and swap, as on x86-64. |
| ARM-17 | Tested | Thread creation and join | `__rt_spawn` in the [runtime](runtime.s) maps a region with a guard, a stack and a thread-local block, then calls `clone` with `CLONE_SETTLS`. The thread unmaps its region and exits when its function returns. A program that links C starts its threads with `pthread_create` instead, detached, with a 64 KiB guard, so that libc knows them. [diff.sh](tests/diff.sh) runs the repo's [thread programs](../../tests/library/threads) (scoped and detached threads, joins, `Mutex`, `Condvar`, `OnceLock`, `LazyLock`, parking, timeouts and atomics) and the [destructor programs](../../tests/programs/destructors), whose threads each keep an `Rc` in a thread local. Their output and status match the MIR interpreter, and each passed 40 repeated runs. Modal arm64, 4 vCPUs. |
| ARM-18 | Tested | Atomic ordering between threads | The backend lowers every ordering to its strongest form: `ldar`, `stlr`, `casal`, `swpal`, `ldaddal` and the other `al` read-modify-writes, and `dmb ish` for fences. [litmus.rt](tests/diff/litmus.rt) checks message passing with release/acquire and with fences, store buffering with seq-cst operations and with seq-cst fences, a four-thread compare-exchange counter, and mutex and condition-variable wakeups. It matches the MIR interpreter, and five runs of a million rounds each saw no forbidden outcome. Modal arm64, 4 vCPUs. Since `Relaxed` is never weaker, these tests can't catch a wrong weak lowering until one exists. |
| ARM-19 | Tested under qemu | Shared generic code and run-time type tables | A function that calls itself with deeper types (polymorphic recursion) is compiled once, for unknown type arguments, as x86-64's shared code is. It gets its table in `x15` and reads layouts and callees from the slots of x86-64's `Slots`; its recipe is x86-64's `function_recipe`. The table runtime is [tables.s](tables.s), which AnTT prints from x86-64's listings and which no proof covers yet. `tests/config:tables_fit` and `tables_overflow` pass under qemu. A shared function whose code needs more than sizes, alignments and generic calls falls back to an instance per type. |

The [link tests](tests/link.sh) already check some atomic instruction names.
Arm's litmus tools could check `Relaxed` once it gets a weaker lowering.
[Arm documents the litmus test tools](https://learn.arm.com/learning-paths/servers-and-cloud-computing/memory_consistency/arm_mem_model/).

## Example programs

[examples.sh](tests/examples.sh) builds the [examples](../../examples) for AArch64 and natively for x86-64, whose output and status are the expected ones: `chunks` and `rounding` (their tests), the ray tracer's `tests`, and `exprc`, whose output is an x86-64 program that must be byte for byte the native one's and print -21. [zlib.sh](tests/zlib.sh) builds the zlib programs, and [zlib-run.sh](tests/zlib-run.sh) runs them. The ray tracer's `demo` and `claim` are left out: their kernel is AVX2 assembly. All pass on Modal arm64 and under qemu.

## The compiler on AArch64

[compiler.sh](tests/compiler.sh) builds the prover-free stage-1 `bootstrap` compiler (76 crates) for AArch64 with this backend. On AArch64, [compile-exprc.sh](tests/compile-exprc.sh) then uses it to build the standard library and `exprc`'s CLI as the bootstrap builds the compiler. Its 28 interfaces, objects and x86-64 executable must be byte for byte the ones that the x86-64 stage-1 compiler writes from the same sources; the CLI's program prints -21. This passes on Modal arm64 (4 KiB pages, 14 s) and under qemu. The compiler with the prover, which links AnTT's Rust crates, isn't built for AArch64 yet.

## Pick a task

1. Choose a gap by ID.
2. State the exact operation, mode, and expected result.
3. Search the AMD64 backend for code or proofs that can serve both targets.
4. Add a test. If the backend rejects the case, record the error.
5. Run the test on AArch64 hardware. Compare the result with the reference.
6. Update the row and its evidence. Recount the percentages if the rows change.

To print the current count from this file, run this command in its directory.

```sh
awk -F '|' '/^\| ARM-[0-9]+ / {total++; if ($3 ~ /Tested/) done++}
    END {printf "%d of %d cases (%.0f%%)\n", done, total, 100*done/total}' COVERAGE.md
```

## Reuse Rattle code

The emitter already uses the MIR optimizer, generic instance selection, and
the layout engine. See [whole-program lowering](src/whole.rt).

Start with the generic [processor interface](../../compiler/backend/refinement/function/src/Processor.antt)
and its [function theorem](../../compiler/backend/refinement/function/src/Function.antt).
Audit frame layout, call lowering, and ELF layout for shareable code.
Give each target its own register rules, calling convention, and relocations.
If code moves out of the AMD64 backend, run the AMD64 tests for that code.

## Formal proof work

1. Use the [DeepMind ARM64 model](https://github.com/google-deepmind/code-verification/tree/main/arm64-semantics) as a reference for sequential instructions.
2. Port the instruction forms that the first AnTT checker needs.
3. Check the same MIR rules on several small functions, including the KV predicate.
4. Bind the proof to the linked bytes. State the assumptions about the loaded image.
5. Extend the checker by MIR operation. Record proof coverage separately from the test percentage.

The DeepMind model covers one thread. ARM64 threading needs separate rules for
shared memory. Rattle's [thread refinement](../../compiler/backend/refinement/threads/src/Theorem.antt)
uses an x86-style store-buffer model. [ArchSem](https://github.com/rems-project/archsem)
provides a reference for ARM weak memory.
