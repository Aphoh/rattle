# AArch64 in AnTT

This folder has a model of the A64 instructions of an AArch64 processor, for one thread, in [AnTT](../../antt). It is a translation of a part of the Lean model of [google-deepmind/code-verification](https://github.com/google-deepmind/code-verification) at `d0650dd`: the folders `Arm64/Trusted/ISA` and `AsmCore`. [`NOTICE`](../NOTICE) gives the licenses of that model and of the test data. The [Lean model](../README.md) of this folder is a different model. Both agree with the same recordings of real processors.

| Folder | Contents |
|---|---|
| `AArch64` | The model, its proofs and its tests |
| `../conformance` | The programs that write the tests |
| `../test/hardware` | Recordings of real processors, which the Lean model uses too |
| `../third_party` | The license texts of the sources |

## The model

The model is for the instructions that Rattle's AArch64 backend emits:

- integer arithmetic, with and without flags
- logical, move-wide, bitfield, multiply and divide instructions
- conditional select and compare
- loads and stores in each addressing mode, pairs, exclusives, CAS, CASP and LSE atomics
- branches, system registers, barriers, hints and prefetches
- scalar IEEE-754 floating point with FPCR = 0
- SIMD and FP loads and stores, integer NEON, and vector floating point (FADD, FSUB, FMUL, FDIV, FCMEQ, FCMGE, FCMGT, FMAX, FMIN, FMAXNM, FMINNM)

For an instruction that the model does not have, `decode` gives `unmodelled w` and the execution gives a fault. For a word with no meaning, `decode` can give `none`, and then the step sets the status `Halted`. A barrier only advances the PC. The model has one thread and no memory order.

Each file says at its top which Lean files it mirrors and where it departs from them.

| File | Lean files | Contents |
|---|---|---|
| `Ops` | `AsmCore/Pure/BitVecOps.lean` | Widths, conditions, `AddWithCarry`, bit operations |
| `Syntax` | `ISA/Syntax.lean` | Registers, addressing modes, `Instr` |
| `Decode` | `ISA/Decode.lean` | `decode : Bits 32 → Option Instr` |
| `Memory` | `AsmCore/Memory.lean`, `ISA/Memory.lean` | Byte memory with permissions and W^X |
| `State` | `ISA/State.lean`, `AsmCore/ExecStatus.lean` | `CpuState` and its accessors |
| `Float` | `AsmCore/Pure/FloatFormat.lean`, `ISA/Float.lean`, `ISA/SimdFp.lean` | IEEE-754 binary16, binary32 and binary64 |
| `Simd` | `AsmCore/Pure/SimdOps.lean` | Integer and FP operations on vector lanes |
| `Eval` | `ISA/Eval.lean` | `execInstPure`. `untag` is ours: see [Tagged addresses](#tagged-addresses) |
| `Semantics` | `ISA/Semantics.lean` | Fetch from executable memory, `Step`, `Steps` |

The model imports `Init`, `Std` and `Base.Bits` of the x86 model. It uses the pinned copy of that model in `rattle/compiler/backend/refinement/model/source`. The names follow the rules of [`x86-model/x86/antt/README.md`](../../x86-model/x86/antt/README.md). To use the model, mount `AArch64` as `AArch64` and turn on the native extension `nat`. `unfolding AArch64.Unfold.all` lets `refl` run the model. After a change to a model file, run `python3 gen-unfold.py`, which writes `AArch64/Unfold.antt`.

## Tagged addresses

Linux sets up the processor so that it ignores the top byte of a user address. A program can keep a tag there. `untag` in `Eval` removes this byte for each load, store and jump through a register. If bit 55 is set, the address does not change, because no user address has this bit. DeepMind's model does not have this rule. In that model, an access at a tagged address faults.

## Proofs

`AArch64/Proofs/Mem` proves the laws of memory that the backend proofs use. They give the value of a byte after a write, and they show when a range is readable. [`arm64/chip`](../../rattle/compiler/backend/arm64/README.md) proves the other facts that the backend needs.

## Check

```sh
../check.sh
```

`check.sh` does these steps:

1. It runs `rattle/bootstrap/mounts/generate.sh`, which writes the pinned x86 model to `rattle/build`.
2. It checks the model, the proofs and the tests with an empty cache.
3. It checks the result again with both kernels of `antt-core`, with the native extension `nat` and no axioms.

The script needs `antt` and `antt-core` on `PATH`, Bash 4.4 or later and GNU tools. `JOBS` sets the number of threads. The default is 4.

## Tests

The tests are in `AArch64`. Each is a `refl` that the kernel checks.

| Files | What they test | Source of the expected values |
|---|---|---|
| `Conformance/DecodeCorpus` | `decode` of 317 words, at most two of each shape of instruction | The DeepMind model |
| `Conformance/ExecCorpus` | One step of each of the 316 words that decode | The DeepMind model |
| `Conformance/FpNeonDeepMind` | Decode and one step of 177 words of scalar FP, SIMD loads and stores, and integer NEON. 12 more tests of 6 words that the model does not have. | The DeepMind model |
| `Conformance/FpHardwareFloat` | 146 results and FPSR flags of scalar and vector FP | [`lean-hardware-float`](https://github.com/kim-em/lean-hardware-float) |
| `Conformance/VecFpSail` | Decode and execution of 26 vector FP instructions | QEMU. The script also checks the words against Sail. |
| `Conformance/HardwareCases` | 40 single instructions | [Recordings](../test/hardware/README.md) of real processors |
| `Conformance/HardwareCalls` | 256 function calls | [Recordings](../test/hardware/README.md) of real processors |

A test of `ExecCorpus` or `FpNeonDeepMind` compares these parts of the state:

- the registers, SP, PC and the flags
- the status and the exit code
- FPSR, TPIDR_EL0 and DIT
- the schedule of exclusive failures
- the memory near the access

It lists only the values that differ from the start state in `Conformance/Support`. A test of `FpNeonDeepMind` also compares V0 to V7.

These tests show that the model agrees with other models and with some recordings, for the words that they have. They do not prove that a processor behaves as the model says.

## Write the tests again

The commands below write the test files again, and the result is equal to the files here. First, set these variables in `arm64-model`:

```sh
G=$PWD/conformance
C=$PWD/antt/AArch64/Conformance
```

`DecodeCorpus`, `ExecCorpus` and `FpNeonDeepMind` need code-verification at `d0650dd`, with the Lean version that its `lean-toolchain` names. The words came from AArch64 programs that are not in this repository, so the commands take them from the files:

```sh
python3 $G/thin.py --words $C/DecodeCorpus.antt /tmp/corpus.bin
python3 $G/thin.py --words $C/FpNeonDeepMind.antt /tmp/neon.bin
cd CODE_VERIFICATION/arm64-semantics/Arm64
lake build Arm64.Trusted.ISA.Semantics
lake env lean --run $G/Gen.lean $C 1000 /tmp/corpus.bin
python3 $G/thin.py 2
lake env lean --run $G/GenFpNeon.lean $C/FpNeonDeepMind.antt /tmp/neon.bin
```

To add words to the two corpora, give `Gen.lean` more files. Each file holds the raw `.text` of a program (`aarch64-linux-gnu-objcopy -O binary -j .text`). `thin.py 2` keeps at most two words of each shape.

`FpHardwareFloat` needs `lean-hardware-float` at `c910b26`:

```sh
cd LEAN_HARDWARE_FLOAT
lake build AArch64Float.Ref.Ops
lake env lean --run $G/GenHardwareFloat.lean $C/FpHardwareFloat.antt
```

`VecFpSail` needs a copy of [`sail-arm`](https://github.com/rems-project/sail-arm), `aarch64-linux-gnu-gcc` and `qemu-aarch64-static`:

```sh
python3 $G/gen_vecfp_sail.py SAIL_ARM/arm-v9.4-a/src/instrs64.sail $C/VecFpSail.antt
```

`HardwareCases` and `HardwareCalls` need only Python:

```sh
python3 $G/gen_hardware.py $G/../test/hardware $C
```

## Audit against the source

An audit compared each definition of the model with its Lean source at `d0650dd`. It also compared results for
random words, states and floats. Lean computed each result and AnTT checked it. No instruction that both
models run gave a different result, apart from tagged addresses.

Some instructions are not in the model: they fault. The audit found these other differences:

- `untag` drops the tag of an address. See [Tagged addresses](#tagged-addresses).
- Vector floating-point arithmetic runs in the model. The source faults.
- The model faults on some SIMD forms that the source runs.

In three SIMD groups, the model runs only these forms:

- Shift by immediate: the modified immediate, `SHL`, `USHLL`, `USHR`, `SRI`, `SLI`
- Integer operations on three registers: `AND`, `BIC`, `ORR`, `ORN`, `EOR`, `BSL`, `BIT`, `BIF`, `ADD`,
  `SUB`, `CMEQ`, `CMTST`, `CMGT`, `CMGE`, `CMHI`, `CMHS`, `SSHL`, `USHL`, `ADDP`
- Operations on two registers: `REV64`, `REV32`, the compares with zero, `NOT`, `ABS`, `NEG`, `FABS`, `FNEG`

`AArch64/Audit` has the tests of the audit. `Cases` has the tests that `../conformance/GenAudit.lean` wrote
from `../conformance/audit-cases.txt`. These cases reach instructions and branches that the other tests do not
reach. `Rules` has tests that a person wrote for rules that the source does not have.

To write `Cases` again, build `Arm64.Trusted.ISA.Semantics` in `arm64-semantics/Arm64` of the DeepMind
checkout. Then run this command there:

    lake env lean --run …/arm64-model/conformance/GenAudit.lean cases …/arm64-model/conformance/audit-cases.txt …/arm64-model/antt/AArch64/Audit

To compare other random words and states:

1. Run `GenAudit.lean` with the arguments `random SEED 6000 6000 6000 6000 …/conformance/audit-templates.txt OUTDIR`.
2. Copy the `.antt` files from `OUTDIR` into `AArch64/Audit`.
3. Add a `mod` line to `Audit/Lib.antt` for each file.
4. In `arm64-model/antt`, run `antt check --no-advice FILE` for each new file. This option reports failures fast.
5. Read each failure. Expect failures for tagged addresses, vector floating-point arithmetic and SIMD forms
   that the model does not have.
6. Delete the copied files and their `mod` lines.
