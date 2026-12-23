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
the PC: this is the single-threaded semantics, and this folder has no model of
the ARMv8 memory order. The branch `archive/arm64-frozen-elf` has an earlier one, in `antt/AArch64/MemoryModel`.

## Proofs

`antt/AArch64/Proofs/Mem` proves, without axioms, what a read sees after a write, at the same address or at
disjoint ones (`Apart`, modulo 2^64), and that writes keep every byte's permission.
[`arm64/chip`](../rattle/compiler/backend/arm64/README.md) proves the rest of what the backend needs.

## Checking

`sh check.sh` checks everything with a fresh cache, and runs both kernels of `antt-core` on the
result, with the native extension `nat` and no axioms allowed. It needs `antt` and `antt-core` on
`PATH`.

## Conformance

`antt/AArch64/Conformance` holds tests that the DeepMind Lean model wrote:

- `DecodeCorpus`: `decode w` is what Lean's `decode` gives, for 512 words. They are from ELFs that an earlier
  AArch64 backend emitted, with up to five words for each shape of instruction.
- `ExecCorpus`: for those words that decode, the registers, SP, PC, flags, status, FPSR, TPIDR_EL0, DIT,
  exclusive-failure schedule and the memory around the access after `execInstPure` from the state
  `Conformance.Support.start` are what Lean's `execInstPure` gives. Each test lists only the observed values
  that differ from those of `start`.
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

where each `TEXT` is the raw `.text` of an ELF (`aarch64-linux-gnu-objcopy -O binary -j .text`), and
`python3 conformance/thin.py 5` here, which keeps five words of each shape.
After a change to a model file, `python3 antt/gen-unfold.py` rewrites `AArch64.Unfold`.
