# Verified Rattle Cat x86 companion checkpoint

The existing bootstrap checkout on the cluster built `//tests/programs/cat:cat`
using the compiler and logic already present. The only executable built for
this fixture was Cat. Bazel completed with 49 action-cache hits and five
sandbox actions. The exact command and bootstrap setup are recorded in
`bazel.log` and `rebuild.sh`.

- ELF `cat`, identical to Bazel's `cat.verdict` action output,
  SHA-256 `ba81ad48646e243bb6ae3655d46ead153eefb3381e969db2b43f7eed4635f84f`.
- `cat.theorem` compiler artifact SHA-256
  `f4a9ed51c669dfa636fa49143558c20e2ab0da725355000359f9fc9f54b015e1`.
- `cat.verdict.cache/Program.oantt` module SHA-256
  `ee6756789d958d1ae5204ee0324745096169ad5448832a834d9d292715635216`.

Both stock kernels replay the exact source verdict `Program.theorem`,
which shows `IsVerified x86_64` for Cat's entry and guarantee, and
`Program.proved_program`, which gives source program correctness. This
closure includes 48,226 items in 2,032 modules. See `verdict.both.log`.

Both stock kernels also accept the concrete x86 ELF parsing, loadability,
no-writable-code check, exact caller and executable syscall bytes, the
file-specific linker wrapper, and the existing x86 shared send adapter.
This closure includes 44,551 items in 922 modules. See `image-stock.log`.
All named roots report no axioms. The two closures replay separately because
the source verdict uses the bootstrap library versions, and the loader and
adapter check use the prepared shared-send project.

The separate hardware replay on these same ELF bytes observes
`read(0, buffer, 4096)` blocked at saved RIP `base + 0x3cfc`, then observes
the input echoed and process exit 0 after supplying the input. The syscall
is at `0x3cfa` in `_read`, called by Cat at `0x3063`.

The compiler's verified build path consumes the Cat source verdict and
constructs `IsBuiltFrom` inside the compiler to emit this ELF. The emitted
AnTT cache retains the source theorem, without a reified per-ELF
`IsLinkedAt` or reached `CoreAt` witness. The exact file-specific typed
premise is `X86CatVerdictBytes.Linker.CatLinkerEvidence`, followed by the
reached linked process and Linux `Sees` witness for the same held read.
The compiler invocation, byte-checked ELF, and source verdict are therefore
pinned to one companion, with the direct kernel composition to the shared
send-memory rule still open.

## Replay

```sh
tar -xzf x86-cat-verdict-objects.tgz
ANTT_CORE=/path/to/antt-core ./replay-objects.sh verdict-objects image-objects
ANTT=/path/to/antt ./replay-source.sh /path/to/prepared/x86-held-send /path/to/new-output
python3 observe.py
```

The source replay regenerates and compares the full ELF byte quotation.
`observe.py` uses Linux's per-process syscall view and takes the packaged
ELF as input. The stock object replay is self-contained with the object
archive.
