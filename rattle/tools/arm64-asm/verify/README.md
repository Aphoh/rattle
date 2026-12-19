# Wrapping addition on AArch64

`AArch64.Proofs.Add.add_returns` describes the linked wrapping-u64-add function
emitted by the whole-program backend, on the A64 model in
[arm64-model](../../../../arm64-model/README.md). Given the recorded instruction
words loaded and executable at the entry and a call with a 16-aligned SP above a
writable, non-executable 48-byte frame clear of the code, the model takes 14
steps. The function returns to the
incoming X30 with the wrapping sum in X0. It restores SP, preserves the flags
and all registers except X0, X9 and X10, and leaves memory outside its private
48-byte stack frame unchanged. A concrete call and image witness the
preconditions. See [the theorem](../../../../arm64-model/antt/AArch64/Proofs/Add.antt)
and [proof regressions](../proofs/src/Checks.antt), which run the model on
changed code, permissions and stacks.

`Arm64Mir.add_agrees` also proves that X0 agrees with Rattle's
`binary_value (add wrapping)` on the input registers interpreted as unsigned
64-bit values, for every state that `add_returns` covers. See [the operator theorem](../proofs/mir/src/Lib.antt).

## Reproduce

From the `rattle/` directory containing `tools/`, run the following with the
Rattle compiler, the host `arm64_asm` emitter, AArch64 GNU binutils, Python 3.10
or later, and `antt` and `antt-core` on PATH. Set `ARM64_ASM` to the emitter
path if it is outside the build directory. The fixture expects the library
artifacts built by [bodies.sh](../tests/bodies.sh).

```sh
bash tools/arm64-asm/tests/add-fixture.sh build/arm64-test build/arm64-add
sh tools/arm64-asm/verify/check-add.sh build/arm64-add/add.elf
python3 -B tools/arm64-asm/verify/elf_test.py
python3 -B tools/arm64-asm/verify/bind_add_test.py
```

The check compares the 60 linked instruction bytes with the proof fixture,
checks the direct caller branch, and checks both projects with both kernels in
fresh caches. The machine proof enables the native natural-number extension.
The Rattle operator proof also enables the native character and string
extensions used by Rattle's language semantics. On Grace the fixture process
should exit with status 42.

For incremental proof edits, stay in `tools/arm64-asm/proofs` and reuse a
project cache. The checker runs directly on the AnTT modules without compiling
the Rattle backend or regenerating the ELF.

```sh
export ANTT_CACHE_DIR="$PWD/../../../build/arm64-proof/antt-dev-cache"
mkdir -p "$ANTT_CACHE_DIR"
antt check -j 4 src
```

The bridge from ELF to the AnTT image currently trusts the Python reader and
its supported Linux ELF layout. The theorem uses the sequential A64 model,
checked against DeepMind's Lean model on the words of the emitted corpus, and a
single-threaded call. The captured optimized MIR assigns local 2 the wrapping `u64` sum
of parameters 0 and 1 and returns local 2. Its item ID is
`12617cb16359a5d5`. The operator theorem covers the sum itself. Reading the
serialized MIR, tracking its locals and return, and proving the correspondence
to the Linux loader remain separate tasks.
