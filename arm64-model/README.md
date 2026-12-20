# AArch64 in AnTT

`antt/AArch64` mirrors the trusted sequential A64 ISA of the DeepMind model
([google-deepmind/code-verification](https://github.com/google-deepmind/code-verification),
`Arm64/Trusted/ISA` and `AsmCore` at `d0650dd`), for the instructions that Rattle's ARM64 backend
emits: integer and flag-setting arithmetic, logical, move-wide, bitfield, multiply/divide,
conditional select/compare, loads and stores in every addressing mode, pairs, branches, system
registers, barriers, hints, prefetches, exclusives, CAS/CASP, LSE atomics, scalar IEEE-754
floating point (FPCR = 0), SIMD/FP loads and stores, integer NEON, and per-lane vector floating
point (FADD/FSUB/FMUL/FDIV/FCMEQ/FCMGE/FCMGT/FMAX/FMIN/FMAXNM/FMINNM). It reuses the
`Init`/`Std`/`Base.Bits` of `../x86-model/x86/antt` and follows the naming rules of its README;
each file says which Lean file it mirrors and where it departs.

| File | Mirrors |
|---|---|
| `Ops` | `AsmCore/Pure/BitVecOps.lean`: widths, conditions, `AddWithCarry`, bit operations |
| `Syntax` | `ISA/Syntax.lean`: registers, addressing modes, `Instr` |
| `Decode` | `ISA/Decode.lean`: `decode : Bits 32 → Option Instr` |
| `Memory` | `AsmCore/Memory.lean`, `ISA/Memory.lean`: byte memory with permissions and W^X (incl. 128-bit SIMD) |
| `State` | `ISA/State.lean`, `AsmCore/ExecStatus.lean`: `CpuState`, `vregs`, `fpsr` and accessors |
| `Float` | `AsmCore/Pure/FloatFormat.lean`, `ISA/Float.lean`: bit-exact IEEE-754 binary16/32/64 (FPCR = 0) |
| `Simd` | `AsmCore/Pure/SimdOps.lean`, `ISA/SimdFp.lean`: integer NEON and per-lane vector FP helpers |
| `Eval` | `ISA/Eval.lean`: `execInstPure` |
| `Semantics` | `ISA/Semantics.lean`: fetch from executable memory, `Step`, `Steps` |

Every other instruction decodes to `unmodelled w` and faults when executed. Barriers only advance
the PC: this is the single-threaded semantics, and the ARMv8 memory model is a separate layer.

## Proofs

`antt/AArch64/Proofs` proves things about the model, without axioms:

- `Mem`: what a byte, 32- or 64-bit read sees after a 64-bit write, at the same address or at
  disjoint ones (`Apart`, modulo 2^64); that writes keep every byte's permission, so fetch and
  the permission checks see through them.
- `Insn`: what `execInstPure` does for ADD/SUB (immediate and register), STR/LDR off SP and
  STP pre-index/LDP post-index on SP once their alignment and permission checks pass.
- `Add`: `add_returns`, the wrapping-add fixture `rt_f1` on this model. From a state that is
  `Ready` (at `entry`, the fifteen words loaded and executable, SP 16-aligned with 48 bytes below it
  readable, writable, not executable and clear of the code), `Steps` runs 14 steps to a state
  that `Returns`: x0 is the wrapping sum of x0 and x1, PC is the caller's x30, SP, x29 and the flags
  are restored, every register other than x0, x9 and x10 is kept, and memory outside the frame and
  every permission are unchanged. The loaded-image premise stays explicit;
  `rattle/tools/arm64-asm/verify/bind-add.py ADD_ELF` checks that `entry` and the words in
  `Add.antt` are what the linked ELF holds and that `main` calls `entry` with a BL. The regressions
  and the MIR operator theorem `Arm64Mir.add_agrees` are in `rattle/tools/arm64-asm/proofs`.
- `Run`: `runWith h n s`, an executable runner of at most `n` steps whose SVCs `h` answers or
  declines, and `runWith_sound`, that each run is a `Steps` trace of any SVC relation that holds
  of `h`'s answers; `run` declines every SVC.

## Linux

`antt/AArch64/Linux` is a single-threaded process under Linux on AArch64, for 4 KiB, 16 KiB and 64 KiB
pages (`Abi.PageSize`):

- `Abi`: the generic system-call numbers, errnos and auxv keys it uses.
- `Process`: `Proc`, what Linux keeps beyond the CPU state (page size, where the last mapping went,
  each signal's handler and what the process has written), and `LinuxSvc`, the SVC relation for the
  calls of the runtime's startup and of single-threaded code:
  - `exit`, `exit_group`: end the process with the low byte of x0.
  - `mmap` (anonymous, read-write), `munmap`, `mprotect`, `mremap` (MREMAP_MAYMOVE): whole pages,
    placed anywhere free from `lowest` (`mmap_min_addr`) up and below 2^48, or ENOMEM and EINVAL.
  - `write`: takes some of the bytes, at least one unless there are none, and records them; or
    fails with an error from outside the process; to a closed pipe, SIGPIPE ends the process unless
    its handler is SIG_IGN, and then the call gives EPIPE.
  - `rt_sigaction(sig, act, NULL, 8)`: records `act`'s handler, or EINVAL and EFAULT.
  - `prlimit64(0, resource, NULL, old)`: the stack's soft and hard limits from the launch (`Launch.stackSoft`,
    `stackHard`; nothing sets them), and for another resource any limits with the soft one at most
    the hard one.
  - `sysinfo`: any 112 bytes. `sched_yield`: 0.
  - `futex`: with one thread a wake wakes no one, and a wait gives EAGAIN, ETIMEDOUT or EFAULT.

  Any other call or case has no answer, so no run passes it: other numbers, `oldact` and new
  limits, other processes, a wait that blocks forever, and running a handler.
- `Load`: `start p img l`, the state `execve` gives a static `Image` (its PT_LOAD segments mapped by
  whole pages of size `p`, `.bss` zeroed) with the stack of `Launch` `l` (argc, argv, envp and an
  auxv with AT_PHDR, AT_PHENT, AT_PHNUM, AT_PAGESZ, AT_ENTRY and AT_RANDOM), every register zero and
  pc at the entry; `launchOk` is what the launch and image must satisfy.
- `Run`: `runLinux`, which answers each of these calls with one choice that Linux may make (all of
  a `write`, limits of 8 MiB and none, a machine with 4 GiB, a mapping just below the last one) and
  stops at the rest, and `runLinux_sound`: every run is a `Steps` trace of `LinuxSvc`.

## Memory Model

`antt/AArch64/MemoryModel` is a separate, axiom-free AnTT mirror of the ARMv8 "other-multi-copy-atomic"
axiomatic memory model (herd's `aarch64.cat`; Pulte et al., POPL 2018), defined as a relation over
candidate executions rather than modifying the sequential `AArch64.Semantics`:

- `Rel`: binary relation algebra (`Union`, `Inter`, `Seq`, `Inv`, `Dom`, `Plus`, `Acyclic`,
  `EmptyRel`, rank-based acyclicity `acyclic_of_rank`, and short-cycle refutation helpers).
- `Model`: `Event`, `Execution E`, derived relations (`sameLoc`, `intRel`/`extRel`, `poLoc`, `fr`,
  `ca`, `rfi`/`rfe`, `coi`/`coExt`, `fri`/`fre`, `obs`, `dob`, `aob`, `bob`, `ob`), and the three
  consistency axioms (`Internal`, `External`, `Atomic`, `Consistent`).
- `Litmus`: kernel-checked litmus tests (`mp_dmb_forbidden`, `mp_plain_allowed`,
  `mp_stlr_ldar_forbidden`, `sb_dmb_forbidden`, `lb_plain_allowed`, `casal_excl_forbidden`).
- `Lock`: general axiomatic correctness theorems for Rattle's runtime lock protocol as emitted in
  `arith`'s `__rt_main` (`casal_mutual_exclusion`, `lock_critical_section_ordered`,
  `lock_release_acquire_mp`, `swpal_no_lost_update`, `swpal_handoff_ob`), plus a concrete
  non-vacuity witness (`lock_handoff_allowed`).
- `HerdLitmus`: 51 kernel-checked ARMv8 litmus conformance proofs (19 `Allowed` / `Consistent X`,
  32 `Forbidden` / `Consistent X → ⊥`) generated by `conformance/gen_herd_litmus.py` and
  cross-checked against `herdtools7`'s `catalogue/aarch64/tests/kinds.txt` (33 directly matched
  against `kinds.txt` + 18 classic MCA / dependency / exclusive variants), covering `MP`, `SB`
  (including `LDAR` vs `LDAPR`), `LB` (including `addr`/`data`/`ctrl` deps), `2+2W`, `IRIW`,
  `WRC`, `ISA2`, `S`, `R`, `CoRR`/`CoWW`/`CoRW1`/`CoRW2`/`CoWR`, and `CAS`/`SWP`/`LDXR-STXR`.
- `IsaEvents`: instruction-to-event mapping (`instrEvents`, `InstrOutcome`, `hasWrite`, `hasRmw`)
  connecting `AArch64.Syntax.Instr` to `AArch64.MemoryModel` events (plain `ldr`/`str`,
  `ldar`/`ldapr`/`stlr`, `ldxr`/`stxr`, `cas`/`casal`, LSE `atomicRmw`, `dmb sy/ish/ld/st`, `isb`),
  with kernel-checked lemmas proving event kinds and `hasRmw ≡ hasWrite` for every atomic emitted
  by `rattle/tools/arm64-asm/src/ops.rt` (`casal`, `swpal`, `ldaddal`, `ldclral`, `ldsetal`,
  `ldeoral`, `ldar`, `stlr`, `dmb ish`) plus failed `CAS` / `STXR` read-only / no-write behavior.
- `ScToArmv8`: connects finite interleaved runs of `AArch64.Linux.Threads.ProcSteps` and
  `AArch64.Linux.MultiRun.runSchedule` via `IsaEvents.instrEvents` to candidate executions
  (`traceExec`, `stepsExec`, `scheduleExec`), and proves **SC ⊆ ARMv8** (`sc_implies_consistent`,
  `traceExec_consistent`, `procSteps_consistent`, `runSchedule_consistent`): every sequentially
  consistent interleaved run yields a candidate execution that is `Consistent` under `aarch64.cat`.
- `TopoSort`: constructive, axiom-free topological ranking (`rankFuel`, `topo_rank`,
  `nodup_sublist_len`) for any acyclic decidable relation over a finite event list `elems`.
- `DrfSc`: defines `ScExplainable`, `IsScAtomic` (`IsAcq ⊎ IsRel`, excluding `AcqPC`/`LDAPR`),
  `RcScAtomics`, `SynchronizesWith`, `HappensBefore`, `Conflicts`, `DataRaceFree` (at least one
  plain access; atomic-vs-atomic conflicts are not races), and `WellFormed`; proves
  `sc_explainable_implies_consistent`, `sw_implies_ob`, `rel_acq_chain_ob`,
  `drf_rel_acq_no_stale_read`, `scRel_acyclic`, **`drf_sc_converse`** (**DRF-SC for ARMv8 with
  RCsc acquire/release atomics**, including RMW contraction for `rmw_adj`), and **`drf_sc_equiv`**
  (`Consistent X ↔ ScExplainable X`).

The Linux model itself is sequentially consistent: `AArch64.Linux.Threads` interleaves whole
instructions over one memory. `ScToArmv8` shows that each of its runs is allowed by `aarch64.cat`,
but not the converse, and the converse fails in general: plain accesses may be reordered (MP, SB,
LB above). So a theorem about the model's runs holds of a real chip only for code whose every
ARMv8 execution has an SC explanation. The planned route is `drf_sc_converse`: Rattle's code uses
only plain accesses and RCsc atomics (`rattle/tools/arm64-asm/proofs`, `Arm64.MemOrder`, for
`arith` and `hello`), and its source never races, so it remains to show that every ARMv8 execution
of the code is race-free, with the kernel's synchronizing calls (`clone`, futex wake/wait) as
events. Until then, SC is an assumption of the multi-threaded statements.

Not modelled yet: signal delivery and faults as signals, the vDSO, threads (`clone`), files and the
other calls, and the random placement of the stack within its mapping. `rattle/tools/arm64-asm/proofs`
proves that the whole linked wrapping-add fixture exits with 42 as such a process
(`Arm64.AddProcess.add_process`), and that two programs with the runtime's own startup (`mmap`,
`prlimit64`, `sysinfo`, `rt_sigaction`) run to the end: `hello` writes "Hello, world!\n" to
descriptor 1 and exits with 0, and `arith` exits with 42 (`Arm64.RuntimeProcess`).

## Checking

`sh check.sh [ADD_ELF]` checks the words in `Proofs/Add.antt` against `ADD_ELF` when given, then everything with a fresh cache and runs both kernels of `antt-core` on the
result, with the native extension `nat` and no axioms allowed. It needs `antt` and `antt-core` on
`PATH`.

## Conformance

`antt/AArch64/Conformance` holds tests that the DeepMind Lean model wrote, over every distinct
32-bit word in the `.text` sections of the ELFs the ARM64 backend emitted:

- `DecodeCorpus*`: `decode w` is what Lean's `decode` gives, for all 20,881 words.
- `ExecCorpus*`: for the 20,880 words in the subset, the registers, SP, PC, flags, status, FPSR,
  TPIDR_EL0, DIT, exclusive-failure schedule and the memory around the access after
  `execInstPure` from the state `Conformance.Support.start` are what Lean's `execInstPure` gives;
  each test lists only the observed values that differ from those of `start`.
- `FpNeonDeepMind`: 366 kernel-checked `refl` tests generated from the pinned DeepMind Lean model
  (`d0650dd`) via `conformance/GenFpNeon.lean` covering 177 scalar FP, SIMD load/store, and integer
  NEON instructions (observing V0..V7 alongside GPRs, NZCV, FPSR, and memory from `startFp`), plus
  12 negative tests confirming unmodeled words (`CRC32`, `SVE`, `AES`, `DC ZVA`, `LDNP`/`LDR lit`
  SIMD) still decode to `unmodelled w` and fault.
- `FpHardwareFloat`: 146 kernel-checked `refl` tests generated via `conformance/GenHardwareFloat.lean`
  from `kim-em/lean-hardware-float` (`AArch64Float.Ref`, Apache-2.0) as an independent FP oracle,
  verifying bit-exact binary32/binary64 scalar FP (result bits + FPSR flags under FPCR = 0) and all
  26 per-lane vector FP instructions (`FADD`/`FSUB`/`FMUL`/`FDIV`/`FCMEQ`/`FCMGE`/`FCMGT`/`FMAX`/
  `FMIN`/`FMAXNM`/`FMINNM` on `4S`/`2S`/`2D`).
- `VecFpSail`: 52 kernel-checked `refl` tests generated via `conformance/gen_vecfp_sail.py`,
  cross-checking vector-FP decode against `rems-project/sail-arm` (`arm-v9.4-a/src/instrs64.sail`
  `__DecodeA64_DataProcFPSIMD`, ARM ASL-derived) and execution + FPSR against `qemu-aarch64-static`.

Each is a `refl` that the kernel checks. To write them again, build `Arm64.Trusted.ISA.Semantics` in
the DeepMind checkout, then run there

    lake env lean --run …/arm64-model/conformance/Gen.lean …/arm64-model/antt/AArch64/Conformance 1000 TEXT…

where each `TEXT` is the raw `.text` of an ELF (`aarch64-linux-gnu-objcopy -O binary -j .text`).
After a change to a model file, `python3 antt/gen-unfold.py` rewrites `AArch64.Unfold`.
