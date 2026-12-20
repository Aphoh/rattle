# Prove the lean-zip decompressor on Grace

The target is the unmodified `examples/zlib:decompress` program with the
`lean-zip` codec. The program reads one complete stream on standard input.
It writes the decoded bytes and returns 0 for a valid stream. It writes no
bytes and returns 2 for an invalid stream. The existing contract also covers
I/O errors. Resource limits and host behavior remain subject to the Rattle
model. See the [program contract](../../examples/zlib/decompress/src/main.rt).

## Pinned inputs

| Input | Revision or hash |
|---|---|
| ARM64 compiler and runtime from [PR 27](https://github.com/Aphoh/rattle/pull/27) | `b3806850475bd52761ae1f4e90bbd15cf5a31f4a` |
| Model and refinement from [PR 30](https://github.com/Aphoh/rattle/pull/30) | `f644f3109dd059de8dd965918546791756263133` |
| Exact ELF, SHA-256 | `3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866` |
| Target | AArch64 Linux on NVIDIA Grace with 64 KiB pages |

If a runtime change changes the ELF, record a new hash. Recheck the
byte-specific proofs and rerun the native tests on the new file.

## Checklist

1. **Freeze the fixture.** Build from the pinned source. Record the ELF, MIR
   bodies, optimized MIR, and function addresses. Run valid, corrupt, and
   boundary inputs on Grace. This step is complete for the hash above.
2. **Prove the loader.** Connect the ELF parser to the exact loaded text.
   Check TLS, zero-filled memory, and the entry point. Include 64 KiB launch
   conditions. The replay bundle covers these checks in the model.
3. **Prove runtime startup at 64 KiB.** Adapt the existing `hello` proof.
   Use the actual stack bounds, TLS, and input pointers for this executable.
   From each launch accepted by the 64 KiB model, both kernels checked a
   path through `prlimit64`, the stack-default store, and the return to
   `_start`. The same path now covers the argument and environment walk
   and records the relocated stack-top store. It then enters
   `__rt_arguments` and writes the original `argv` and `envp` pointers
   to the linked slots. Both argument-count paths reach the common
   environment-loop entry at `0x410228`. An exact launch has a matching initial
   shared-machine state, including its memory rights. The page-aware
   `mmap`, `munmap`, and `mremap` simulations are checked against the same
   model as stdin, given the host classification and ownership premises.
   The remaining startup and per-step ownership proofs
   are open.
4. **Connect stdin and stdout.** Add `read` requests and replies to the
   ARM Linux model. Connect them to the shared Rattle I/O trace. Cover
   short reads, EOF, errors, and calls that wait. Reuse the existing
   `write` refinement. Both kernels checked the shared stdin request and
   reply simulation and the resulting Linux-to-MIR theorem. The proof
   still needs to connect the linked read stub to the decompressor's call.
5. **Prove emitted functions.** Reuse the MIR function theorem. Check
   linked instructions against MIR one operation at a time. Compose the
   checks through branches, calls, loops, and the runtime. Two strict
   additions in the real ELF have local proofs. One linked leaf routine,
   `Drop::drops_nothing`, has an `Implements` proof with explicit MIR
   lookup, placement, and stack premises. The linked `__rt_fill`,
   `__rt_copy`, and `__rt_repeat` helpers have memory-effect proofs. The
   three call sites in `rt_f26` are checked from the call instructions
   through the helper returns, given the required arguments and memory.
   The near copy branch has a machine-checked result for distances 2–31
   and every legal run length, with the caller's window and stack conditions.
6. **Prove single-thread execution.** Establish that every reachable
   system-call instruction has a number that cannot create a thread.
   The direct control-flow audit found no reachable thread-creation call.
   Both kernels checked the syscall number at each of the 14 certified
   sites when execution enters its setup instruction with intact text.
   Every finite modeled process trace from an accepted 64 KiB launch
   preserves executable bytes and permissions, including across ordinary
   CPU steps. The remaining invariant must track reachable PCs, return
   addresses, and entry to the certified syscall setups.
   A kernel-checked lemma gives unchanged thread IDs if the proof
   establishes the no-clone condition for every reachable state.
7. **Compose and replay.** Connect the existing codec contract to the
   ELF theorem. Replay both AnTT kernels from a fresh cache. Run the same
   ELF on Grace and record the assumptions and results.

## Coverage for this ELF

| Obligation | Checked |
|---|---|
| Emitted MIR routines with a caller-facing `Implements` theorem | 1 of 83 (1.2%), with explicit setup premises |
| Syscall sites in the audited direct closure with checked syscall numbers | 14 of 14, given entry through the setup instruction and intact text |
| End-to-end decompression theorem | Open |

## Reproduce the native run

Use the pinned compiler revision above with the Linux x86-64 compiler
tools from release `rattle-3237c1496` and GNU AArch64 binutils 2.42.
Run these commands from its `rattle/` directory.

```sh
ulimit -s hard
tools/arm64-asm/build.sh
tools/arm64-asm/tests/zlib.sh lean-zip
sha256sum build/arm64-test/zlib/lean-zip/decompress
```

Run those exact bytes on Grace. The recorded 64 KiB runs covered valid,
corrupt, and boundary inputs, a seven-byte pipe read followed by more
input and EOF, and errors on both stdin and stdout. A traced run with a
32 MiB soft stack limit stored 32 MiB. A run with an 8 GiB soft limit
stored the 8 MiB fallback. Both decoded the same valid input correctly.
Two further traces checked the stack-top value against the actual launch
stack, with an empty environment and with populated arguments and
environment. The linked `argv` and `envp` stores also matched the launch
vector in both cases.

## Proof artifacts

The [replay bundle](zip-grace/) contains the ELF packer, loader and startup
proofs, the combined stdin and mapping patch, and native test scripts.
Additional proof work and full replay logs live in the ignored local
work directory `rattle/build/zip-proof/`.

See [the backend status issue](https://github.com/Aphoh/rattle/issues/91)
for the merge order of the upstream work on the fork.
