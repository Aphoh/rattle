# Long distance-one source trace

The pinned optimized `rt_f26` has two different loops for filling at
distance one when the run is at least 16. The compiler lowered both
copy operations to MIR `copy_nonoverlapping`.

- [Unit.Trace.reduce](../unit/src/Trace.antt) follows the common
  distance-one entry to the actual seed load at end minus one.
- [Trace.loaded](src/Trace.antt) takes the loaded byte and exposes the
  two slice temporaries, the byte temporary, and the repeated-array
  allocation. It follows all three length tests and computes the
  actual 8,208-byte limit on each tail copy.
- [Trace.allocated](src/Trace.antt) starts with the allocated array's
  address. It reduces the rest of the function to explicit operations.
  [Array](src/Array.antt) proves the aggregate encoder places the
  initialized seed at every offset of the 16-byte temporary.
  [Seed.reduce](src/Seed.antt) advances by 16 while enough bytes remain
  and the cursor is below 256. It exits with a positive prefix, after
  at most 16 iterations.
- [Loops.run](src/Loops.antt) releases the temporary before handing
  the resulting cursor to [Tail.reduce](src/Tail.antt). Each transfer
  loads from the start of the prefix, then writes at the cursor. The
  length is the minimum of the cursor, remaining run and 8,208. This
  implies positive progress, disjoint source and destination, and no
  write past the run. The final trace includes disposal of all remaining
  scopes and return of end plus run.

The trace is conditional on matching context and layouts, the
initialized seed value, 64-bit bounds and disjointness of the
allocated array from each 16-byte destination. It preserves each
temporary allocation and memory effect as an operation of the shared
denotation. Applying the shared memory interpreter to these operations
and proving the long arm's `Reaches IsExit` remain open.

## Replay

Add this directory to the [unit bundle](../unit/README.md). From the
CPU proof directory run

```sh
ANTT_CACHE_DIR=$(mktemp -d) sh bulk-one/replay.sh
```

Use a stable cache for incremental work. With `--proof-only`, the external repeat and MIR
checks must be run separately.
Changing the predicted tail bound from 8,208 to 8,209 fails at
`Control.capped` and `Control.take`.

A fresh replay passed both kernels across 990 modules and 62,882 items.
