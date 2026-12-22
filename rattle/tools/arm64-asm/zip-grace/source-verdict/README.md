# Lean-zip source verdict

The two audited source roots are `Program.theorem` and
`Program.whole_releases`. The stock new and proved AnTT kernels
checked 98,908 exported items across 4,293 modules. Neither root
depends on an axiom. The replay enabled the stock natural-number,
character and string extensions. The default 50 million steps per
task ran out during one heap proof. Both kernels passed the same
closure at 500 million steps per task.

All 21 body payloads in the original native build's
`complete-mir/bodies.tar.gz` match the corresponding files from the
source-verdict build byte for byte. The comparison checks both exact
compiler version lines before comparing the payloads. The raw hashes,
shared payload hashes, proof closure manifest and root statement hashes
are recorded here.

The verdict expresses the source contract for the quoted linked program.
A checked correspondence between that program and the ARM emitter's
pruned and optimized inputs remains open. The frozen ELF proof also
needs the remaining linked calls and reached process transitions.

## Reproduce

Apply `emit-whole-releases.patch` at the root of the pinned source tree
used by the Grace proof bundle. Build the compiler on Linux amd64 using
the repository bootstrap instructions. Run the stock lean-zip example
target from the `rattle` directory, using the compiler just built.

```sh
bazel build --define=variant=lean-zip --define=checked=off \
  --//bazel:rattle=//:bootstrapped //examples/zlib/decompress:decompress
```

Keep the Bazel dependency outputs as well as the final verdict cache.
Build the closure serializer with the parent bundle's
`closure-exporter.patch` as in `replay-closure.sh`. Set
`ANTT_CLOSURE_EXPORTER` to its executable and put stock `antt-core` on
`PATH`. Pass the Bazel bin directory, the original body archive and
an empty writable output directory.

```sh
sh replay.sh /path/to/bazel-bin /path/to/complete-mir/bodies.tar.gz /path/to/output
```

The serializer extracts the closure. The unmodified kernels independently
check it. The reproduction script verifies that its closure manifest
matches the recorded manifest.
