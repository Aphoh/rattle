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
