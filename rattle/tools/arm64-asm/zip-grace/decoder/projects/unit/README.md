# Distance-one short repeats

[Bridge.simulate](src/Bridge.antt) gives a shared
`RattleFunction.Function.Simulation` from the pinned optimized MIR and
linked `rt_f26` entry to `IsExit` for **distance 1 and runs 1 through 15**.
`Bridge.reaches` gives the corresponding `Reaches` statement. At the
[fast caller](../caller/README.md), run 1 goes through the inline arm,
so runs 2 through 15 are the relevant part of this theorem.

All premises in [Entry](src/Bridge.antt) concern the initial call.

- The function and environment must match the pinned capture, ABI,
  slice layout, types, linked placement and table setup. The source
  context is the shared 64-bit model used in the other helper proofs.
- The call provides 768 private stack bytes in addition to reserved
  stack. The temporary slice slot fits 382 bytes with alignment 8.
  Text is protected and the destination lies above linked text.
- The slice pointer has the stated nonzero address and block ID. End
  is at least one. Address plus end plus 32 fits 64 bits, and end plus
  run plus 64 fits the native slice length. The window is separate
  from private stack.
- The real, writable, live block has no holes and covers the byte at
  end minus one and the requested output bytes. The seed is initialized.
  Output bytes can start uninitialized.

The proof derives the source-side load, loop and stores, the exact
access history, the stack slots and their freshness for arbitrary
concurrent block IDs, and agreement on every live byte. No premise
asserts a later memory relation or a successful execution.

## How it works

[Seed](src/Seed.antt) and [Scope](src/Scope.antt) expose the common
distance-one load and three enclosing scopes. Even a zero-length run
would load the seed. [Short](src/Short.antt) follows the first length
test and opens the fourth scope. [Trace](src/Trace.antt) reduces the
selected denotation to exactly one byte load, four allocations, one
store per output byte, one loop step between consecutive stores, four
matching frees and return of end plus run. The final store is a
separate statement outside the loop.

[Run](src/Run.antt) executes those operations with the shared local
memory interpreter. [Space](src/Space.antt) places the two slice slots
at SP minus 768 and SP minus 384, and the two byte slots at SP minus
386 and SP minus 385. [Edit](src/Edit.antt) proves unrelated blocks
survive and temporary blocks die. [History](src/History.antt) supplies
the native helper's exact read and write rights.
[Agreement](src/Agreement.antt) relates the edited window and all
other visible bytes to the linked return.

[exact.patch](exact.patch) exposes the distance-one arm's existing
exact preservation bound through the combined native return record.
Other arms retain their 32-byte snapshot behavior. The patch is applied
only to the staged copy after the multi-iteration extension.

This theorem leaves zero-length and long distance-one runs outside its
scope. The latter use 16-byte bulk copies and a separate tail loop.
Full `Implements` and proving that earlier decoder work establishes the
caller's premises remain open.

## Replay

Add this directory to the [multi bundle](../multi/README.md). From
the CPU proof directory run

```sh
ANTT_CACHE_DIR=$(mktemp -d) sh unit/replay.sh
```

Use a stable cache for incremental edits. With `--proof-only`, run the
external MIR quotation and repeat fixture checks separately.

Advancing every predicted store by one byte fails at both
`Store.put` and `Store.final`.

A fresh replay passed both kernels across 995 modules and 63,070 items.
