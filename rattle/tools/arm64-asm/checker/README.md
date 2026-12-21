# ARM64 MIR-to-ELF checker

The first case is lean-zip's `Table::new` at `0x4219b4`. The checker
reuses the fixed Grace loader, Rattle MIR denotation, layout encoder,
AArch64 step proofs, and linked copy and repeat proofs. A small extractor
reads the frame size and temporary register from the linked prologue.
AnTT checks the proof against its own ELF model and checks the return value
against the layout of the value returned by the captured MIR.

The accepted proof starts at the function entry in a running CPU state
with the text loaded according to the 64 KiB Linux model. The caller
supplies the writable stack within the x28 guard, the nonoverlapping
writable x8 result slot above the callee frame, and an admitted return
address in x30. The result relates every defined MIR byte in the
28,176-byte return object. It also proves return, restoration of SP and
x29, preservation of x28 and memory permissions, and unchanged bytes
outside the frame and result. Six padding bytes may have any value.
The checked function uses the linked copy and repeat helpers.

This case allows a different frame size and temporary register for the
prologue. The body, its internal stack offsets, its entry address, and the
helper entry addresses are those of the pinned executable. Manual lemmas
identify the byte ranges produced by the linked code. The encoding proof
then checks their relationship to MIR without reference to the frame
layout. See [coverage and open acceptance tests](COVERAGE.md).

## Replay the same proof after a rebuild

Use the x86-64 Linux tools and pinned inputs from the
[fixed ELF replay](../zip-grace/README.md). The baseline and variant use
the same serialized Rattle inputs. The variant is built by a small change
to the emitter for the `Table::new` item. That change selects x16 in place
of x15 and adds 16 bytes of local stack space.

Run the PR 27 `tools/arm64-asm/tests/zlib.sh lean-zip` build to obtain the
serialized inputs. Pass its `rattle/build/arm64-test/zlib/lean-zip`
directory as `RTBS`. The order and hashes are in [rebuild/](rebuild/).
Use the pinned PR 27 source archive and an output directory that does
not yet exist.

```sh
checker=/path/to/rattle/rattle/tools/arm64-asm/checker
bash "$checker/rebuild/reproduce.sh" "$PR27_ARCHIVE" "$RTBS" "$OUT"
sh "$checker/../zip-grace/replay.sh" --prepare-only "$PR30_SOURCE" "$OUT/baseline.elf"
sh "$checker/replay.sh" "$PR30_SOURCE" "$OUT/baseline.elf"
sh "$checker/replay.sh" "$PR30_SOURCE" "$OUT/variant.elf"
```

Use an empty disposable checkout for `PR30_SOURCE`. The checker reuses it
without changing those prepared files. Each replay uses an empty cache by
default. For sequential edits, set `ANTT_CACHE_DIR` to a dedicated
absolute path to reuse elaboration for the same fixture and ELF hash.
Both kernels still replay the resulting cache. The replay enables the
pinned AnTT release's native natural number, character, and string
extensions. Set `ANTT_JOBS` to change the number of worker threads.

| Input | Baseline | Rebuilt variant |
| --- | --- | --- |
| ELF SHA-256 | `3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866` | `8d42c1048e677ea73125c1f9fb651c09987483695353dc6584c6fb9ddec1b169` |
| Assembly SHA-256 | `83671681842b8b74676a7c4c2e758a5beb84853826e6dfe92ee2d37e725d54cb` | `62a94aac887be6bdbed52247c63cea5c8a5eae4a6f07752b97dc626d17c633d5` |
| Bytes reserved including x29 and x30 | 58,000 | 58,016 |
| Size register | x15 | x16 |
| Native Grace fixtures | 17/17 | 17/17 |

On a Grace host with 64 KiB pages, use
`python3 grace/fixtures.py ELF` for each ELF and compare its printed
SHA-256 to the table above.
The [recorded results](grace/fixtures.log) include all three DEFLATE block
types, 32 KiB and 64 KiB boundaries, damaged streams, and I/O errors.

The checker rejects a changed linked call even when frame extraction still
succeeds. To reproduce, use `python3 redirect-repeat.py ELF redirected.elf`
on the baseline and run the table replay on `redirected.elf`. AnTT rejects
the first repeat-call proof because the machine branch now targets
`__rt_copy`. The altered file is only an input to the checker.

## Next case

`Bits::fill_last` branches on the input length and conditionally calls the
linked copy helper. The [MIR quotation](fill-last/FillLastMir.antt) is
generated from the recorded compiler output. To check the quotation,
run the following from this directory.

```sh
python3 quote-fill-last.py ../zip-grace/decoder/fixture/decompress.mir.gz \
    --check fill-last/FillLastMir.antt
```

Run `sh replay.sh --fill-last-prefix "$PR30_SOURCE" "$OUT/baseline.elf"`
to check the native prefix. The entry proof assumes the compiler's caller
frame layout, a readable input suffix of zero to seven bytes, and a stack
disjoint from those input bytes. It follows linked `__rt_repeat`, skips or
takes the linked `__rt_copy` call, and gives the exact eight scratch bytes.
A separate native lemma computes how many bytes fit in the bit reservoir
when the incoming bit count is below 64.

On Grace, `python3 grace/trace-fill-last.py ELF` observes the exact branch
and checks both successors. This test sets a temporary breakpoint in the
traced child. Each ELF hit the skip and six-byte copy cases while decoding
an independently compressed empty output. [Branch trace](grace/fill-last-branches.log)

The full function proof still needs the input-dependent return values
linked to MIR and a replay after a rebuild changes this function.
Whole-program decompression and thread exclusion are tracked with the
[fixed ELF proof](../ZIP-PROOF.md).
