# Decoder proof replay

Run this separately from the [process replay](../README.md), using a fresh
copy of the pinned PR 30 source and the same Grace ELF. The two checkpoints
use different Linux model overlays. The decoder replay builds disposable
proof projects and checks the two captured MIR additions, the leaf routine,
and the repeat routine and its helpers. It checks the capture and linked words
before elaboration and replays both AnTT kernels.

```sh
sh replay.sh /path/to/disposable-pr30-source /path/to/decompress
```

With GNU AArch64 binutils on PATH, cross-check the first `__rt_main`
call's ELF symbol, instruction words, and optimized MIR invocation.

```sh
python3 -B fixture/check-first-call.py /path/to/pr30-source /path/to/decompress
```

- [Leaf refinement](projects/ref/) checks `Drop::drops_nothing`.
- [Zero-run simulation](projects/zero/) connects the actual `rt_f26` MIR
  tree to the linked return, given its entry and memory premises.
- [Near-match simulation](projects/match26/) covers the actual MIR and
  linked instruction sequence for distances 2 through 31.
- [MIR memory execution](projects/effect/src/Adapter.antt) constructs
  actual allocations, frees, loads, stores, and loop steps for the
  near-match case from a per-access plan. The plan includes memory and
  type evidence and a postcondition relating the exact shared bytes to
  the native result.
- [Single near-match iteration](projects/history/src/Single.antt) derives
  the access plan and all 32 resulting bytes for `0 < run ≤ distance`
  and `1 < distance < 32`. Its premises describe the ABI entry, window
  layout, initialized source bytes, and memory access history.
- [Near-match loop](projects/multi/src/Bridge.antt) covers every legal
  run length at distances 2–31. Each iteration proves the overlapping
  32-byte copy from the memory at that iteration, including the padding
  stored by the last iteration.
- [Short distance-one repeat](projects/unit/src/Bridge.antt) covers runs
  of 1 through 15 bytes. It derives the seed load, byte stores, stack
  lifetimes, and exact output from the initial ABI and window premises.
- [Long distance-one source trace](projects/bulk-one/src/Trace.antt)
  reduces the pinned MIR to both copy loops, including the initialized
  16-byte temporary, tail-copy bounds, and frees.
- [Long distance-one simulation](projects/bulk-run/src/Bridge.antt)
  relates those loops to the linked return, given source memory
  operation and history witnesses. The [entry-based proof](projects/bulk-full/README.md)
  derives those witnesses from the initial frame, window and layout facts.
- [Fast decoder call site](projects/caller/) checks the linked dispatch
  to `rt_f26` and the continuation at `0x421714`. Its shared theorem
  follows the actual MIR call and return at distances 2–31 given the
  helper's entry and memory premises. The [distance-one caller
  theorem](projects/caller-full/src/Lib.antt) uses the same continuation
  for all linked distance-one helper calls.
- [Inline match copy](projects/inline/src/Bridge.antt) checks the shared
  MIR and native path for a run bounded by both the distance and 32.
  It checks the full 32-byte snapshot and returns to the same decoder
  continuation. It requires the initialized source window and the
  writable destination in its entry state.
- [Match dispatch](projects/dispatch/src/Lib.antt) checks the linked
  choice between the inline path and the helper when the run is at
  most 32 bytes or the distance is below 32. The preceding history
  guard pairs the native rejection of an invalid distance with the
  captured MIR error branch.
- [Table lookup](projects/lookup/src/Lib.antt) supplies the guard's
  valid native continuation by checking the intervening 21 instructions.
  It pairs the shift, remaining count, and table index with the
  captured MIR. The [shared table load](projects/table/src/Lib.antt)
  resolves the field projection and dynamic index, relates the
  decoded entry to the native word, and resumes the MIR dispatch.
  It assumes the enclosing declaration layouts and a live initialized
  table whose bytes agree with the native mapping.
- [All match paths](projects/all/src/Lib.antt) includes the far-copy
  loop and proves the final native length and copied bytes for all
  admitted matches. The shared path resolves the table load and enters
  the selected MIR branch. The [shared far-loop proof](projects/far-loop/src/Lib.antt)
  follows the emitted MIR through the far loop and result assignments,
  matching the native output and five result fields at the join.
  Establishing the entry assumptions and verifying the remaining
  decoder continuation are open.
- [Distance prefix](projects/distance/src/Lib.antt) checks the packed
  distance symbol, linked base table, reserved-symbol rejection, and
  history guard. The [far-match composition](projects/far-link/src/Lib.antt)
  connects this prefix to the checked far-copy loop and its MIR results.
- [Length prefix](projects/length/src/Lib.antt) starts at native
  `0x421298` and MIR local 116. Given the two packed hits and live
  window and table facts, it derives the run length from the linked
  tables and follows the far match to the shared and native join at
  `0x421714`. It proves the length bound of 3 through 258.
- [Packed-hit selection](projects/hit/src/Lib.antt) starts at
  `0x4211fc` and MIR assignment 107. It checks the direct hit and the
  secondary-table lookup against the same initialized table bytes,
  then follows the length and far-match paths to the join. Its
  premises include the preceding root-table hit and caller layouts.
- [Root-table lookup](projects/root/src/Lib.antt) starts at
  `0x4211cc` and MIR assignment 104. It computes the root index
  from the bit buffer and checks the linked table read. It follows
  either selected hit through the successful far-copy join given
  the initialized table, caller layout and decoding premises.
- [Nonliteral guards](projects/guards/src/Lib.antt) start at
  `0x421124` and check the captured MIR's end-of-block and length-symbol
  classification. The end-of-block branch reaches `0x421180` and the
  reserved-symbol branch reaches the linked error continuation. With
  the packed table and caller premises, valid symbols flow into the
  direct or secondary table lookup and far-copy join.
- [Main-symbol split](projects/literal/src/Dispatch.antt) starts at
  `0x421074`. It checks the literal store, next main-table hit and
  switch entry at `0x421744` against the captured MIR. It also classifies
  end-of-block and reserved symbols and composes both successful far-match
  selections with the linked join under their distinct caller premises.
- [Main-hit bit consumption](projects/consume/src/Dispatch.antt) starts
  at `0x421048`. It checks the bit shift and remaining-bit subtraction
  two MIR locals use, then composes the symbol split and both far-match
  paths. It takes the selected main-table hit and its available-bit bound
  as premises.
