# AArch64 in AnTT

`antt/AArch64` mirrors the trusted sequential A64 ISA of the DeepMind model
([google-deepmind/code-verification](https://github.com/google-deepmind/code-verification),
`Arm64/Trusted/ISA` and `AsmCore` at `d0650dd`), for the instructions that Rattle's ARM64 backend
emits outside SIMD/FP: integer and flag-setting arithmetic, logical, move-wide, bitfield,
multiply/divide, conditional select/compare, loads and stores in every addressing mode, pairs,
branches, system registers, barriers, hints, prefetches, exclusives, CAS/CASP and the LSE
atomics. It reuses the `Init`/`Std`/`Base.Bits` of `../x86-model/x86/antt` and follows the naming
rules of its README; each file says which Lean file it mirrors and where it departs.

| File | Mirrors |
|---|---|
| `Ops` | `AsmCore/Pure/BitVecOps.lean`: widths, conditions, `AddWithCarry`, bit operations |
| `Syntax` | `ISA/Syntax.lean`: registers, addressing modes, `Instr` |
| `Decode` | `ISA/Decode.lean`: `decode : Bits 32 → Option Instr` |
| `Memory` | `AsmCore/Memory.lean`, `ISA/Memory.lean`: byte memory with permissions and W^X |
| `State` | `ISA/State.lean`, `AsmCore/ExecStatus.lean`: `CpuState` and its accessors |
| `Eval` | `ISA/Eval.lean`: `execInstPure` |
| `Semantics` | `ISA/Semantics.lean`: fetch from executable memory, `Step`, `Steps` |

Every other instruction decodes to `unmodelled w` and faults when executed. Barriers only advance
the PC: this is the single-threaded semantics, and the ARMv8 memory model is a separate layer.

## Checking

`sh check.sh` checks everything with a fresh cache and runs both kernels of `antt-core` on the
result, with the native extension `nat` and no axioms allowed. It needs `antt` and `antt-core` on
`PATH`.

## Conformance

`antt/AArch64/Conformance` holds tests that the DeepMind Lean model wrote, over every distinct
32-bit word in the `.text` sections of the ELFs the ARM64 backend emitted:

- `DecodeCorpus*`: `decode w` is what Lean's `decode` gives, for all 20,881 words.
- `ExecCorpus*`: for the 20,851 words in the subset, the registers, SP, PC, flags, status, FPSR,
  TPIDR_EL0, DIT, exclusive-failure schedule and the memory around the access after
  `execInstPure` from the state `Conformance.Support.start` are what Lean's `execInstPure` gives;
  each test lists only the observed values that differ from those of `start`.

Each is a `refl` that the kernel checks. To write them again, build `Arm64.Trusted.ISA.Semantics` in
the DeepMind checkout, then run there

    lake env lean --run …/arm64-model/conformance/Gen.lean …/arm64-model/antt/AArch64/Conformance 1000 TEXT…

where each `TEXT` is the raw `.text` of an ELF (`aarch64-linux-gnu-objcopy -O binary -j .text`).
After a change to a model file, `python3 antt/gen-unfold.py` rewrites `AArch64.Unfold`.
