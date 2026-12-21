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

Run `python3 test-rejections.py "$PR30_SOURCE" "$OUT/baseline.elf"` to
check three separate failures. The tests redirect the first repeat call
to copy, replace the return instruction with a trap, and add 16 to the
frame size in the generated certificate while retaining the original ELF.
Each test requires rejection at the corresponding AnTT proof. The mutated
ELFs are used only as checker inputs.

## Input-dependent branch and runtime calls

`Bits::fill_last` branches on the input length and conditionally calls the
linked copy helper. The [MIR quotation](fill-last/FillLastMir.antt) is
generated from the recorded compiler output. To check the quotation,
run the following from this directory.

```sh
python3 quote-fill-last.py ../zip-grace/decoder/fixture/decompress.mir.gz \
    --check fill-last/FillLastMir.antt
```

The pinned emitter reported a 24-byte `Bits` value with fields at offsets
0, 8, and 16, and a 16-byte slice with fields at offsets 0 and 8.
Run `sh rebuild/capture-fill-last-layout.sh "$PR27_ARCHIVE" "$RTBS"`
to regenerate the [type declarations and layout report](fill-last/layout.txt)
and check that the emitted assembly is unchanged.

Run `sh replay.sh --fill-last "$PR30_SOURCE" "$OUT/baseline.elf"` to
check the native function. It starts at `0x41c554` and returns to the
decoder at `0x418e34`. The theorem assumes the stated caller frame and
return slot, a readable input suffix of zero to seven bytes, a stack
disjoint from those input bytes, and an incoming bit count below 64.
It follows linked `__rt_repeat`, skips or takes the linked `__rt_copy`
call, and proves the exact eight scratch bytes. It proves the native result
fields, restored frame and saved registers, and the memory footprint.
The cursor advances by the smaller of the available byte count and the
number of whole bytes that fit. The returned word combines the previous
word with the shifted, zero-padded little-endian input.

Run `sh replay.sh --fill-last-symbols "$PR30_SOURCE" "$OUT/baseline.elf"`
to audit the native function under two caller layouts. The checker
specializes the existing symbolic plans in the temporary source tree.
Both use the same linked instructions at `0x41c554`, initialization result,
branch and copy proofs, and word and update proofs. The caller frame
bounds and result addresses are relative to SP at function entry.

| Caller | Reader in x0 | Result in x8 | Return PC in x30 | Writable bytes above SP |
|---|---:|---:|---:|---:|
| Block header | SP + 248 | SP + 272 | `0x418e34` | 296 |
| First slow symbols refill | SP + 160 | SP + 184 | `0x41e678` | 208 |

`SymbolsFillLastFull.fill_last` assumes the second layout's entry registers,
frame, permissions, readable suffix, count bound and intact text. It proves
native steps to the supplied continuation, the three result words, the
specified preserved registers, the restored SP and the write bounds.
Its 304-byte callee frame is unchanged. The second layout still needs a MIR certificate.

On a prepared Grace source tree containing `FixedSymbolsShortCall`,
run `sh replay.sh --fill-last-symbols-caller "$PR30_SOURCE" "$OUT/baseline.elf"`.
This also checks `SymbolsFillLastCallsite.process_symbols_short_refill`
from `0x41e628` through the join at `0x41e69c`. The caller proof supplies
the helper arguments, reader contents, output slot and continuation.
It takes the native entry state, intact text, source and length slots,
reader words, count below 64, a writable 208-byte caller region,
a guarded 304-byte helper frame and the readable, separate suffix
of zero to seven bytes. It gives the single-thread process path, output
words at SP + 120, frame and permission preservation, and the two
write bounds. The decoder must still establish the entry conditions.

Run `sh replay.sh --fill-last-symbols-hit "$PR30_SOURCE" "$OUT/baseline.elf"`
on a prepared Grace tree containing the fixed decoder and symbols call
proofs. This also checks `SymbolsFirstShortHit.first_short_hit`.
It starts at `0x419798` with the constructor-return state, decoder memory
and slots, original Bits words, intact text, the read-only length and
extra tables, and incoming count below 64. It requires an ordered,
readable suffix of zero to seven bytes below the stack and outside the
table pair. The deepest helper frame needs 1,952 bytes below entry SP.
The proof reuses the existing 1,776-byte region and requires room,
stack guard and write permissions for the additional 176 bytes.
It derives the short branch, refill, join and literal/length root hit
at `0x41e768`, retaining the refilled Bits and capacity. This lookup
selects a symbol before checking whether enough bits remain to consume it.

Run `sh replay.sh --fill-last-symbols-consume "$PR30_SOURCE" "$OUT/baseline.elf"`
to check `SymbolsFirstShortConsume.first_short_consume` under the same
premises. It compares the actual refilled count with the selected
literal/length code width plus extra bits. With enough bits, execution
reaches `0x41e7cc` with the shifted word at SP+232 and reduced count at
SP+240. Otherwise it reaches `0x41ef38` with memory unchanged since
the root hit. Both paths retain the packed entry, capacity and updated
cursor. The proof ends before dispatch or error handling and makes no
assumption about which branch is taken.

Run `sh replay.sh --fill-last-symbols-stream "$PR30_SOURCE" "$OUT/baseline.elf"`
to check `SymbolsFirstShortStream.short_word` and `first_short_stream`.
The stream interpretation assumes the input list has the native length,
its unread suffix is exactly the bytes supplied to the helper, and the
original Bits satisfy the position equation and `Buffered` at that
position. It derives the padded word and refilled buffer. Use a prepared
tree with the stage 131 `FixedSymbolStream.origin_buffered` field.
At dispatch, the pre-consumption word at SP+120 remains buffered at
the original position. The code matches the stream and the word, count and cursor
represent the stream after the code and extra bits. At the other
endpoint the stream ends before the selected entry's full width.

Run `sh replay.sh --fill-last-symbols-end "$PR30_SOURCE" "$OUT/baseline.elf"`
on a prepared stage 131 source with the fixed symbols return proofs.
This option uses GNU patch to strengthen the AnTT records in a private
copy before layout specialization. It checks x19 and x24 preservation,
the output pointer, and the saved caller frame across the short helper,
lookup and consumption. Both end theorems are in `SymbolsFirstShortEnd`.

* `returns_short_end` uses a consumed short-path result, dispatch PC,
  symbol 256 and the original end slot to reach the caller at `0x419b8c`.
* `process_returns_first_short_fixed_end` starts at `0x419798` with the
  stream premises, a source match for 256 and seven bits in bounds.
  It derives the hit and the successful count branch. It proves the
  return tag, residual Bits and end in the caller's result, the restored
  frame, and the codec's `decode_one` result for any output and continuation.
  The proof ends before the caller handles the result.

Run `sh replay.sh --fill-last-symbols-iteration "$PR30_SOURCE" "$OUT/baseline.elf"`
to start at the slow symbols loop head, `0x41e490`. The mode checks
the earlier first-symbol and end theorems alongside two new theorems in
`FixedSymbolsShortIteration`. A stage 132 replay uses the bundled
`iteration/FixedSymbolsLoopInput.antt`. A prepared project that already
declares this record uses its own module.

* `runs_short_symbols_iteration` takes an arbitrary loop state satisfying
  the shared caller context, slots, registers, reader, table contents,
  permissions and separation. It requires the 304-byte helper frame,
  fewer than 64 buffered bits and a readable, separate suffix of zero
  to seven bytes. It derives the short refill, lookup and both count
  outcomes. It retains the caller context and both roots.
* `consumes_short_symbols_iteration` adds length agreement, initial
  position and `Buffered`, and the exact unread suffix. The original
  refilled buffer at SP+120 is preserved on both paths. Success at
  `0x41e7cc` gives the consumed stream. Failure at `0x41ef38` gives an
  exhausted byte cursor and fewer bits than the selected entry requires.

Both results are generic over the service relation. They stop before
dispatch or error handling. The loop may be entered after an arbitrary
verified prefix. The proofs do not assume a first constructor call.

Run `sh replay.sh --fill-last-symbols-terminal "$PR30_SOURCE" "$OUT/baseline.elf"`
to check three `FixedSymbolsShortTerminal` theorems. They start at
`0x41e490` with the short iteration's loop and stream premises. If the
prepared tree lacks `FixedSymbolsErrorToCaller`, the replay mounts
the five error-path modules from `iteration/fixed-symbols-error-return.patch`
in a private copy.

* `returns_short_end_iteration` uses a source match for symbol 256
  with seven bits in bounds. It proves the return at `0x419b8c`,
  `decode_one` success, and `Buffered` at the next position using
  the actual word and count at returned SP+896 and SP+904.
* `returns_short_invalid_iteration` takes a padded source match
  whose full width exceeds the available input. It proves exhaustion
  and a return at `0x419b8c` with tag 1 and reason 0. It makes no
  source-level claim about how the caller handles that error.
* `resolves_short_iteration` requires no chosen symbol or count outcome.
  It proves one of those native returns or stops at `0x41e7cc` with
  a successfully consumed non-end symbol and the stream witness.

For a branch register change, run the rebuild with `--fill-last` before
its three arguments and pass its new `variant.elf` to the same replay.
This build uses x10 in place of x9 for the two conditional branch tests.
Six instruction words change. The assembly SHA-256 is
`cb8cc1ea362fbaf694450ad747ca612f8ece441137e46ea2281bf6c66b1233d9` and the
ELF SHA-256 is
`ea226b358bb92b8025d5a6a2781e7b566606c634f97e8facd2a1ed3aa3646d74`.

On Grace, `python3 grace/trace-fill-last.py ELF` observes the exact branch
and checks both successors. This test sets a temporary breakpoint in the
traced child. All three ELFs hit the skip and six-byte copy cases while
decoding an independently compressed empty output. The x10 build also
passed the 17 independent fixtures. [Branch trace](grace/fill-last-branches.log),
[x10 fixtures](grace/fill-last-variant.log)

The function theorem connects native execution to the captured MIR
denotation and the layout of its result. It checks all 24 output bytes
against the native result slot. It also checks the MIR memory requests
against `perform_memory`, starting with one block for the native unread
input bytes. The input block remains unchanged and all four temporary
stack blocks are freed. The source function's frame and table reservations
remain explicit in the denotation.

The memory result is local to this function and its modeled input block.
Lifting it into the decoder's full caller memory, composing whole-program
decompression, and proving thread exclusion are tracked with the
[fixed ELF proof](../ZIP-PROOF.md).

### Dynamic HCLEN short refill

Run `sh checker/replay.sh --fill-last-dynamic-triples PREPARED_PR30_SOURCE ELF`
against the source prepared by the fixed Grace replay. This mode specializes
the shared short refill helper to the dynamic HCLEN caller at `0x41a590`.
It checks a resumed indexed iteration and the exact exhaustion marker on
the insufficient-input route. The array address comes from the shared
dynamic layout (SP + 3583).

The dynamic HCLEN mode also checks the mixed refill adapter and
the initializer-to-array-exit theorem, under the per-reachable-state
`TripleWireAdmission` premises.

## Dynamic symbols after a short refill

The checked call returns from `Bits::fill_last` with the reservoir, bit
count, and cursor expected by the shared dynamic literal/length step.
`follows_first_short_dynamic_literal` checks the actual short callsite
through direct or linked table selection and reaches either the
insufficient-bits branch or the consumed symbol dispatch. It takes the
entered decoder frame, the helper's backed stack, the unread bytes and
permissions, and the two initialized tables as premises.

Run the main bundle's `--prepare-only` mode against a fresh pinned PR 30
source tree and the fixed ELF. Run the checker with the same source tree
and executable.

```sh
sh rattle/tools/arm64-asm/zip-grace/replay.sh --prepare-only "$PR30_SOURCE" "$DECOMPRESS_ELF"
sh rattle/tools/arm64-asm/checker/replay.sh --fill-last-dynamic-symbols-root "$PR30_SOURCE" "$DECOMPRESS_ELF"
```

Both kernels checked 95,822 items and eight named results with no axioms.
[Short refill receipt](../zip-grace/fixture/dynamic-symbols-short-replay.log)
