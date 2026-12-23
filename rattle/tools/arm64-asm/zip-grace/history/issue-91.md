Overall status of the ARM64 (AArch64/Linux) backend: codegen, runtime, tests and proofs, and which PRs hold what. Detailed trackers: #1 (codegen coverage), #8 (formal model and proofs).

## Current verification tracks

- [Reusable AArch64 MIR-to-ELF checker and runtime contracts](https://github.com/Aphoh/rattle/issues/93). Start with `Table::new`, then check an input-dependent branch and runtime call in `Bits::fill_last`. Require replay after a register or stack layout change with the same function proof.
- [Fixed lean-zip ELF on Grace](https://github.com/Aphoh/rattle/issues/94). Keep the pinned ELF, independent native fixtures, and existing AnTT replay. Complete decoder composition and prove whole-program thread exclusion.

For the Grace proof, use the [current status and acceptance checklist in #94](https://github.com/Aphoh/rattle/issues/94#checklist). It links the latest published replay and distinguishes checked proof steps from work still in development.

Each track records its checked claims, premises, missing work, and acceptance tests. The checker tracks MIR forms, ABI obligations, and runtime helper outcomes. The ELF track counts named end-to-end obligations and lists audited declarations separately.

The checker milestone now covers the linked MIR-to-return proofs for `Table::new` and `Bits::fill_last`. Both kernels replayed each proof from clean caches on the fixed ELF and on a real emitter rebuild that changed the function's register or frame layout. All three ELFs passed the 17 native Grace fixtures. [Checker and reproduction](https://github.com/Aphoh/rattle/blob/0c5ff090e24a65606d03f06bfb1a4c1c2905fa21/rattle/tools/arm64-asm/checker/README.md), [coverage and next acceptance tests](https://github.com/Aphoh/rattle/blob/0c5ff090e24a65606d03f06bfb1a4c1c2905fa21/rattle/tools/arm64-asm/checker/COVERAGE.md)

The fixed lean-zip ELF now has independent native Grace runs with 64 KiB pages. The historical codegen and PR status follows.

## Branch layout
- `arm64-codegen` is the integration branch. Merged into it so far: codegen stack #2, #3, #4, #6, #7, #9, #10, #12, and the formal model #11.
- **Codegen/runtime:** #27 (open, targets `arm64-codegen`). It holds all codegen and runtime work since #12.
- **Proofs:** the chain #29 → #30 → `devin/1797755000-x28-relocate`. #29 targets `arm64-codegen`, #30 targets #29's branch, and the proof session has merged #32–#88 into `devin/1797755000-x28-relocate` (the head of #30).
- **Merge order:** #27 first, then #29, then #30. The proofs assume #27's runtime (b38068504).

## Codegen and runtime (#27)
**Done:**
- Integers, 128-bit arithmetic and conversions, floats, NEON/SIMD (shuffles, swizzles, folds, mask selects), `dyn`, static tables, `u128` switches, expose-provenance.
- Foreign calls in both directions (AAPCS64), Rust FFI, separate-object builds.
- Threads and TLS (`TPIDR_EL0`, clone without `CLONE_SETTLS`), plus the system calls the tests use, including `select`.
- Large statics (`large_data`, over 4 GiB) and large code (`large_code`, 4.2 GB of code; slow to build, about 24 GB peak RAM).
- Shared generic code for polymorphic recursion, with run-time type tables. It reuses x86's recipes, and the table runtime is x86's AnTT procedures printed as AArch64. `tables_fit`, `tables_overflow` and `every_size` pass.
- The runtime has the same shape as x86's, so the shared proofs apply:
  - `x28` holds the stack limit, as `r15` does on x86;
  - there is one `__rt_wait`, and system calls go through `__rt_sys_*` routines;
  - page routines follow x86's protocol, including the 2-slot region cache;
  - thread regions are whole pages, and the runtime's words sit below the thread pointer;
  - main's thread-locals are reserved in `.bss`, and main's stack limit keeps a 64 KiB guard;
  - a panic is `udf #1`, and an overflow is `brk #0`.
- **Real bugs fixed along the way:** a C program clearing `environ` crashed at startup (`cleared`); 4 KiB-aligned thread-locals crashed at startup (`aligned`); stack checks switched off after a C call returned near the limit (`ffi/reserve`).

**Test status on b38068504:**
- **qemu:** 77/77 differential programs, 18/18 C/Rust boundary programs, and the object/link checks pass.
- **Focused stack/thread/table sweep (79 programs):** only the known qemu mismatches fail, such as qemu's thread limit.
- **Modal arm64 (gVisor), on the runtime before shared generics:** 835/870 programs. Each of the 34 remaining mismatches is gVisor behaviour that passes under qemu: SIGILL instead of SIGTRAP on overflow, no growth for unlimited stacks, huge `mmap`s granted, and sandbox sockets/timestamps.

**Open items:**
- The full sweep (qemu and Modal) hasn't been rerun since shared generics and b38068504. `large_code_optimized` hasn't been rerun either.
- Nothing proves the AArch64 printing of the table runtime, or the hand-written table stubs in `tables-tail.s`.
- A shared function that needs more than sizes, alignments and generic calls from its unknown types falls back to a copy per type.
- **Runtime request from the proof session, not done:** `__rt_stack_default` should follow x86's `largest_stack` rule, computed from TASK_SIZE 2^48. Then rebuild `arith`/`hello` and send the new ELFs and hashes. This lets the trusted statement use each launch's real stack size.
- No native (non-gVisor) AArch64 Linux runs yet.

## Proofs (#11 merged; #29, #30 and the x28-relocate branch open)
**Done (checked with `--no-cache`, 0 not admitted, no axioms in the project's own libraries):**
- **#11:** an axiom-free A64 ISA mirror with kernel-checked conformance tests against DeepMind's Lean model, a Linux/AArch64 process model, and an AAPCS64 Processor.
- **#13–#21:** FP/NEON, threads and signals, the ARMv8 axiomatic memory model with DRF-SC, and the shared Linux `Arch` record.
- **arith and hello:**
  - `ArithMultiExecutable.arith_multi_compiled : IsMultiCompiledFrom …` and `HelloMultiExecutable.hello_multi_compiled` have no remaining premises (#73, #75).
  - Both hold for every runtime configuration with no inputs, a stack between 2^32 and 2^46, and enough thread overhead (#77).
  - The proofs cover the full multi-thread run on the b38068504 ELFs: startup, the stack claim, `.bss` main TLS, post-claim, `rt_f0`, flush/lock/wait, the page routines, the `Stubs` and exit.
- **Recent fixes to the trusted model:** RLIMIT_STACK and the stack guard gap; unmodelled system calls and clone flags fail visibly; system calls that never return count as hangs (#82–#88).
- Weak-memory stage 1 (#76): the SC assumption is documented, and arith's and hello's code uses only plain or RCsc accesses.

**Open PRs:**
- **#79, #80, #83:** raw ELF bytes through x86's `Elf.parseFor`, and launch inputs (stage B of the launch-derived configuration).
- **#89:** inherited fds, EBADF, per-thread SIGPIPE.
- **#90:** 16 KiB pages.
- **#16, #22–#26, #28:** older open PRs against the ISA branch or `arm64-codegen`. Not yet checked whether #29/#30 supersede them; review before merging or close.

**Decisions waiting on the owner:**
1. **Weak memory:**
   - **A1, recommended:** the ARMv8 axiomatic layer plus DRF-SC, about 6–11 sessions. Its biggest unknown is resolved: source safety already treats data races as faults.
   - **A2:** a promising-ARM operational model.
   - **A3:** `dmb` between all accesses.
   - **A0:** document the SC assumption only (done).
2. **Page sizes:** give the shared middle machine a page-size parameter, with x86 fixed at 4096 (about 2.5–4 sessions). The cheaper alternative states only arith and hello on 16K/64K pages.

**Remaining gaps vs x86:**
- The configuration should come from each launch, as x86's `launched`/`LocalsNeed` do (about 3–5 sessions). It needs the `__rt_stack_default` change above.
- Thread-private or locked arguments for memory only the runtime touches, needed by A1.
- Programs beyond arith and hello, and the AArch64 table runtime.

[Written by Devin](https://app.devin.ai/sessions/64e94819bcfa421c9bc46eda0ba1462d)




