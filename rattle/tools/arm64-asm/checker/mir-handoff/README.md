# Reusing the checked frontend artifact

Rattle's existing `verdict --mir` exports the checked program units,
main item and compilation limits. It serializes optimizer hints
separately. This experiment makes the Arm emitter consume those units.
The emitter decodes the file and checks item identifiers before lowering
the bodies. The existing writer and serialization remain the handoff's
trust boundary. Using this file as input does not certify the generated
machine code.

The fixture contains one function with a checked postcondition that its
return value is 42. The AMD64 compiler and experimental Arm emitter used
the same frontend theorem. Both executables returned 42. The Arm ELF
ran on a Grace CPU with 65,536-byte pages. The emitter also rejected a
malformed MIR file and created no assembly output.

## Reproduce the fixture

1. Use the release compiler and logic at
   `3237c1496bb7566637d2bacf51c67d8c984d4e56` for the frontend. The
   script expects its source at `/scratch/upstream-3237c1496/rattle`
   and prebuilt compiler and AnTT in `/scratch/bin`.
2. Unpack PR 30 at `f644f3109dd059de8dd965918546791756263133` into
   `/scratch/source`. From this checkout's root, apply both patches
   in this directory with `patch -p1`. Run `rattle/tools/arm64-asm/build.sh`
   with `/scratch/bin` on PATH to build `rattle/build/arm64_asm`.
3. On a Linux x86-64 worker with GNU AArch64 binutils, run
   `bash smoke.sh`. Use the SHA-256 and ELF program headers in
   `amd64-and-link.log` to compare the result.
4. Copy `/scratch/mir-smoke-exact-logic/answer.arm64` to Linux on
   Grace. Check its hash and the 64 KiB page size, then run it and
   check exit status 42. See `grace-answer.log` for the recorded run.

The fixture exercises pure, single-threaded MIR. A proof of the emitted
Arm code, input-dependent branch and call coverage, and checks after
register or frame changes are separate acceptance tests. The frozen ZIP
ELF and its proof inputs come from the pinned PR 27 build.
