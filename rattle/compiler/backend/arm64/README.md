# The AArch64 processor for the shared backend proof

The backend proof does not know which processor runs the program. It uses a small virtual machine of about 42 instructions, [`Machine.antt`](../x86/assembler/specs/Machine.antt). A processor joins the proof through one statement, `Follows chip isa` in [`Follows.antt`](../x86/assembler/specs/Follows.antt). The statement says that the processor does what the virtual machine says.

This folder has the AArch64 side of that statement. No file here names a program, an address of a program, or an ELF hash.

**The AArch64 backend is not proved.** The table shows what is complete.

| Part | State |
|---|---|
| The shared proof accepts an `Isa`, and many processor steps for one virtual instruction | Proved. x86-64 meets it. |
| `a64_chip`: registers, flags and wide values of the virtual machine on AArch64 | Defined |
| Straight lines of register instructions (`chip/src/Line.antt`) | Proved for any code at any address |
| `Mov` from a register or a constant, `MovAbs`, `Lea`, `LeaWide`, `Alu Xor` and `Imul` with a register, `Mul`, `Cqo`, `Shift`, `ShiftImm` | Proved for all registers, values and addresses (`chip/src/Registers.antt`) |
| `Alu` with `Add`, `Sub`, `And`, `Or` and `Cmp`, for a register, a constant or memory, with their flags. `Cmov` between registers. | Proved for all registers, values and addresses (`chip/src/Alu.antt`) |
| Loads and stores of 1, 2, 4 and 8 bytes at a register with an offset | Proved for all addresses (`chip/src/Memory.antt`, `chip/src/Access.antt`) |
| Code that is a path and not one line, for example code that ends with a jump | Proved (`chip/src/Path.antt`) |
| The other virtual instructions | Open |
| `IsA64`, the encoding of each virtual instruction | Placeholder. It contains `unproved : ⊥`, so no AArch64 program meets it. |
| Startup, system calls and 64 KiB pages | Open |

## Prove one more instruction

1. If the AArch64 instruction is new, add its effect as a `Gives` fact and its result as a number to `chip/src/Computing.antt`.
2. Add its spelling to `IsSpelled` in `chip/src/Registers.antt`.
3. Use `sets` if it keeps the flags, or `computes` if it leaves the flags unknown.
4. Give the line with `by_one` for one instruction, or with `by_word` if a constant goes through `x16`.
5. Add a word from an assembler to `chip/src/WordTest.antt`.

AArch64 sets its carry after a subtraction when x86-64 clears it. `HasFlags` in `chip/src/Chip.antt` keeps AArch64's rule, so `Add` turns its carry around with two more instructions.

`executes_line` in `chip/src/Line.antt` does the work that all of them share. It turns a line of code into the statement that `Follows` asks for.

The spellings are simple and not yet short. For example, `ShiftImm` puts its count in `x16` first. A shorter spelling changes only its own proof.

## Register use

| Virtual machine | AArch64 |
|---|---|
| The 16 registers, by number | `x0` to `x15` |
| `Rsp` | `x4`. The hardware `sp` must have alignment, and `Rsp` has no such rule. |
| Scratch | `x16` for constants and offsets, `x17` for an operand from memory |
| `Xmm` k | The low 64 bits of `v`k |
| The 32-byte value | `v30`, `v31` |

## Check the proof

Put `antt` on `PATH`. Then run this command from any folder:

```sh
rattle/compiler/backend/arm64/check.sh
```

The script checks the shared theorem for x86-64 and the AArch64 files. Bazel does not run these AArch64 files yet.
