# Compose the first short refill return

The proof starts at the first short-refill caller at `0x418c48` in the
pinned Grace executable. It derives the ABI and input premises for the
call at `0x418e30`, uses the checked `Bits::fill_last` function, and
checks the nine instructions after its return. It supplies the decoder's
existing `JoinFrame` at `0x418e58`. The composed process segment
preserves a single thread, takes no syscall transitions, and retains the
MIR certificate.

The premises are the caller's saved reader state and register arguments,
the guarded writable 600-byte stack range, a disjoint readable suffix
of zero to seven bytes, the bit count and source address bounds, and
intact executable text. The proof covers one of the five direct calls.
The other calls are at `0x41a27c`, `0x41a5dc`, `0x41aafc`, and
`0x41e674`. Their caller slots and return addresses differ.

Continue from the checked join to the common block header when the
returned count is at least three. Check the short-input exit separately.

Prepare the pinned PR 30 source and replay the original ELF using the
[checker instructions](../../checker/README.md). Run the caller replay
with the same prepared source and baseline ELF.

```sh
sh ../../checker/replay.sh --fill-last-caller "$PR30_SOURCE" "$OUT/baseline.elf"
```
