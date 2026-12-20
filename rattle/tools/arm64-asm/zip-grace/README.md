# Lean-zip on Grace proof checkpoint

See [the goal and fixture build commands](../ZIP-PROOF.md). This checkpoint
replays parts of the proof against a fixed ELF and Linux with 64 KiB pages.
The decompression theorem linking the final executable to the source contract
is open.

The source tree for replay is PR 30 at
`f644f3109dd059de8dd965918546791756263133`. Use a **disposable copy** of
that tree on Linux, with Bash, GNU coreutils, patch, Python 3.10 or newer,
and the pinned release's `antt` and `antt-core` on PATH. Supply the unmodified
lean-zip ELF built from PR 27 at `b3806850475bd52761ae1f4e90bbd15cf5a31f4a`.
The script checks its SHA-256 before it generates the AnTT byte model. It then
applies the combined refinement patch, regenerates the ordinary Rattle proof
mounts, and checks the projects incrementally in one fresh cache before
replaying that cache with both kernels.

```sh
sh replay.sh /path/to/disposable-pr30-source /path/to/decompress
```

- `refinement` checks the shared stdin request and reply simulation and the
  page-aware mapping simulation for `mmap`, `munmap` and `mremap`. The individual
  theorems have explicit host classification, ownership and resume premises.
- `zip-argjoin-check` checks a native modeled startup path from every accepted
  launch to the linked address `0x410228`, where `__rt_arguments` begins its next
  environment loop. Both empty and nonempty argument vectors are covered.
- `zip-argv-memory-check` checks the two relocated pointers at `0x460050` and
  `0x460058` as concrete memory reads after the linked stores.

The proofs use the existing sequential AArch64 model, its Linux launch and
syscall relations, and the standard AnTT native extensions. The Python packer
represents the file bytes as integers, and ELF parsing is in AnTT. The final
process proof still needs to compose startup through TLS and stack claims,
connect the program's MIR and runtime calls to the native steps, and prove
the syscall reachability invariant for every execution.

The [native logs](fixture/) record runs of the same ELF on a Grace CPU with
65,536-byte pages. The independent fixture uses Python's zlib to generate
valid streams around 32 KiB and 64 KiB, along with corrupt and truncated
inputs. To rerun those and the stdin and stdout error cases on Grace, use
`python3 fixture/stdin-grace.py /path/to/decompress`.

The native startup trace also checks the stored auxiliary-vector address,
the thread pointer at `0x47eff0`, and its zeroed TLS region before the main
stack-limit query. Given a valid compressed file, run
`python3 fixture/trace-arguments.py /path/to/decompress /path/to/zlib-stream /tmp/decoded empty`.
Pass `populated` in place of `empty` for the populated argument and
environment case.
