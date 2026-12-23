# Experimental AArch64 Linux backend

This tool compiles Rattle MIR (`.rtb` files) on x86-64 Linux. It targets
little-endian AArch64 Linux with Armv8.1-A LSE atomics. Both modes emit
instructions in GNU assembly. GNU `as` encodes the instructions and writes
ELF objects. GNU `ld` resolves relocations, places load segments on 64 KiB
boundaries and inserts long-call veneers.

**The ARM64 backend is unproved.** It runs separately from `rattle build`
and `rattle link`. Use trusted MIR from the same compiler with matching
interfaces. The tool does not check proofs, compiler versions or signatures
across object files. The AMD64 backend theorem does not apply.

The [shared backend proof](../../compiler/backend/arm64/README.md) is the current
path to a proved ARM64 backend.

See the [coverage checklist](COVERAGE.md) for tested cases and open work.

## Build

Run the host commands from the `rattle/` directory with Bash 4 or later,
the checkout's [Rattle and AnTT tools](../../README.md#building-from-source)
and GNU AArch64 binutils (Debian package `binutils-aarch64-linux-gnu`).
The scripts look in `build/` and on `PATH`. Set `ARM64_ASM` to override
the host emitter or `CROSS_COMPILE` to override the `aarch64-linux-gnu-`
tool prefix.

```sh
tools/arm64-asm/build.sh
```

## Whole programs

Pass the main crate and its transitive dependencies as MIR. Exactly one
top-level `fn main() -> u8` is required. The [driver](arm64) assembles
the [runtime](runtime.s) separately and links a static executable that
needs only the Linux kernel. To inspect the generated code, add `-S`
for assembly or `-c` for a relocatable object that still needs the runtime.

```sh
tools/arm64-asm/tests/bodies.sh
arm=tools/arm64-asm/arm64
out=build/arm64-test
lib=("$out"/{core,os,access,heap,global,alloc,std}.rtb)
"$arm" --whole -o "$out/whole" "$out/whole.rtb" "${lib[@]}"
"$arm" --whole -S -o "$out/whole.s" "$out/whole.rtb" "${lib[@]}"
"$arm" --whole -c -o "$out/whole.o" "$out/whole.rtb" "${lib[@]}"
aarch64-linux-gnu-as -o "$out/runtime.o" tools/arm64-asm/runtime.s
"$arm" -o "$out/relinked" "$out/runtime.o" "$out/whole.o"
```

[Whole-program lowering](src/whole.rt) uses Rattle's MIR optimizer,
resolves generic arguments and methods, then walks the reachable concrete
instances. It uses the compiler's layout engine for field projections,
arrays, statics and enum tags, including niche encodings. It emits integer
and [float](src/whole/floats.rt) operations, branches, calls through function pointers, memory operations,
a subset of atomics and [NEON operations](src/whole/neon.rt). Some vector
operations expand into scalar lanes.

[Frames](src/whole/frame.rt) use a private calling convention. The first
eight argument words use `x0` through `x7`, with further arguments on the
stack. Large parameters are passed by address and copied on entry. Results
larger than 16 bytes use a caller-provided buffer in `x8`. SP stays
16-byte aligned. [Register allocation](src/whole/registers.rt) reuses
argument registers for short-lived scalar temporaries between calls and
branches. Frequently read scalars can stay in `x19` through `x28` across
calls. Other values have stack slots.

## Run the repository zlib programs

[The host script](tests/zlib.sh) builds the standard library, codec,
and example crates from the checkout with `rattle interface`,
`codegen-interface` and `bodies`. It resolves the `codec` alias in
[the example's BUILD file](../../examples/zlib/BUILD.bazel) for each
variant. This generates all three executables from the original Rattle
sources. There is no external compression library in the target binaries.

```sh
tests=tools/arm64-asm/tests
"$tests/zlib.sh" faster --amd64
"$tests/zlib.sh" lean-zip --amd64
python3 "$tests/zlib-interop.py" prepare cases.tar.gz
```

The optional `--amd64` also builds the same sources using Rattle's AMD64
backend at `-O3` for differential tests. The Python script requires Python
3.9 or newer with zlib. Transfer `cases.tar.gz` and each variant's
`build/arm64-test/zlib/VARIANT/native.tar.gz` to Linux on AArch64. Unpack
each variant in its own directory and run the following there.

```sh
tar xzf native.tar.gz
tar xzf cases.tar.gz
./zlib-run.sh
```

[The native script](tests/zlib-run.sh) runs `round_trip` and both CLI
filters at levels 0 through 10. It checks empty, text and random inputs,
argument handling, I/O failures and truncated streams. With the optional
`cases/` directory it also decodes independent streams, rejects corrupt
checksums and produces `streams.tar.gz`. Cases include the 32 KiB history
window, lengths 65,535 through 65,537, and a highly compressible 1 MiB
input. Copy each return archive back as `streams-VARIANT.tar.gz`.

```sh
tests=tools/arm64-asm/tests
for variant in faster lean-zip; do
    python3 "$tests/zlib-interop.py" check "streams-$variant.tar.gz"
    "$tests/zlib-diff.sh" "build/arm64-test/zlib/$variant" \
        cases.tar.gz "streams-$variant.tar.gz"
done
```

The first check decodes every compressed stream independently. The second
requires the `--amd64` build and checks byte equality of the two backends'
outputs as well as decompression on AMD64.

## Separate objects and regressions

The smaller [per-crate emitter](src/emit.rt) uses an integer subset of
[AAPCS64](src/abi.rt) for independent objects. It handles direct
non-generic calls, signed and unsigned integers up to 64 bits, pointers,
shared slices, pairs of two word-sized scalars, and selected atomics.
These objects can be mixed with archives and compatible handwritten
assembly. It supports static executables and PIE. A PIE needs
`/lib/ld-linux-aarch64.so.1` for relative relocations and RELRO.

```sh
# Run after build.sh and tests/bodies.sh.
arm=tools/arm64-asm/arm64
out=build/arm64-test
"$arm" -c -o "$out/math.o" "$out/math.rtb"
"$arm" -c -o "$out/app.o" "$out/app.rtb"
"$arm" --pie -o "$out/pie" "$out/app.o" "$out/math.o"
tools/arm64-asm/tests/link.sh
cd "$out"
tar czf native.tar.gz run.sh static pie archive caller far large hello arith kv whole whole-app
```

Unpack on AArch64 Linux and run `./run.sh`. This includes a
[handwritten caller](tests/caller.s), a large frame, a long call, separate
objects, atomics, all 64 states of a small [KV fixture](tests/kv.rt) and
[whole-program calls](tests/whole.rt) with stack arguments and large
results. The KV fixture exercises a small decision function only.

The host checks symbols, RELA records, unwind information, invalid inputs
and linker failures. [Load-map checks](tests/layout.sh) validate the entry
point, non-executable stack and disjoint page-rounded load segments for
4, 16 and 64 KiB kernels. The zlib checks also reject dynamic dependencies,
unresolved symbols and remaining relocations. `ADRP` uses architectural
4 KiB pages on all these kernels.

## Differential tests against the MIR interpreter

Each program in [tests/diff](tests/diff) runs once under the MIR interpreter
on the host and once as an AArch64 executable. Its standard output and exit
status must match. An interpreter abort must end the executable with `BRK`,
which Linux reports as SIGTRAP and gVisor as SIGILL. A program that
reaches undefined behavior in the interpreter fails the build.

```sh
# Run after build.sh and tests/bodies.sh. diff.sh needs each library's MIR.
source bootstrap/steps.sh
for crate in $(crates library/std); do source_step tools/arm64-asm/tests/rattle-aarch64 build/arm64-test "$crate" mir; done
tools/arm64-asm/tests/diff.sh build/arm64-test build/arm64-diff
```

Copy `build/arm64-diff` to AArch64 Linux and run `./run-diff.sh`.

## Current limits

* A crate built through `tests/rattle-aarch64` sees `aarch64` as
  `cfg(target_arch)`, and its `std` reports it as
  `std::env::consts::ARCH`. Avoid target-specific layout assumptions.
  The zlib example's AMD64 assembly codec and the ray tracer's AVX2
  kernel are outside the scope of this tool.
* The runtime supplies argument and environment ranges, memory mapping,
  bulk memory helpers, futex operations, thread creation with per-thread
  local-exec TLS, and the system calls that the x86-64 runtime allows
  and AArch64 Linux has, or does as other calls (`open` as `openat`).
  `epoll`, `select` and the old time calls are refused. Each function checks its frame against
  the thread's stack limit. A call that C makes on a stack of its own
  borrows a stack for its duration. With C, threads start through
  `pthread_create`, and a thread that C started drops its Rattle thread
  locals as it ends.
* The whole-program ABI is internal. C calls in both directions follow
  AAPCS64, and Rust FFI goes through the shims that `rattle shims`
  writes. Floating point, 128-bit arithmetic, SIMD and intrinsics have
  partial coverage. The backend rejects
  unsupported MIR forms. Passing the tests covers the programs and inputs
  exercised, without establishing AMD64 parity.

The MIR reader and some fixtures build on
[wcygan's arm64-asm experiment](https://github.com/wcygan/rattle/tree/87db766366990ce8b995706337026b2a4839e549/rattle/tools/arm64-asm).
