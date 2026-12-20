# Shared execution for long distance-one matches

[Bridge.simulate](src/Bridge.antt) composes the optimized `rt_f26`
MIR with the verified native call at `0x420728` for distance one
and runs of at least 16 bytes. It proves a conditional
`RattleFunction.Simulation` whose goal is the standard `IsExit`.

- [Effects](src/Effects.antt) interprets guards, steps, loads, stores,
  stack operations and return. It generates local memory obligations
  for a supplied postcondition. An allocation chooses its address and
  covers every allowed fresh block identifier.
- [Loops](src/Loops.antt) applies that interpreter recursively to
  both transfers in [the MIR trace](../bulk-one/README.md).
  [Call](src/Call.antt) binds them to the initial load, nested
  allocation scopes, temporary array store and final return.
- [Agreement](src/Agreement.antt) turns pointwise contents of the
  output block and an edit of one window into agreement on every
  visible byte of the native result. It uses the initial state's
  ownership and frame conditions.
- [Bridge](src/Bridge.antt) runs the shared prologue, extracts the
  native arguments, relates the original seed to the processor's
  byte, turns the touched addresses into instruction and data rights,
  and uses the exact native run to establish the shared return.

## Remaining premises

`Entry` specifies the pinned MIR, its layouts, the ABI entry, stack
and address bounds, a writable output window and an initialized seed.
The additional `Operations` premise must be established for valid
entries. Unfolding the plans in `Call`, `Loops` and `Effects` gives
room for stack objects, successful local memory operations, the
loaded byte, temporary disjointness, and a final `Effect` for the
resulting MIR state. The latter records restored CPU, frames and
tables, the return node, a pointwise fill and preservation of all
other visible memory, the read and write history, and text protection.

Neither a native execution nor final cross-machine agreement is a
premise. Proving all the generated memory conditions from initial
data remains necessary for a caller-facing long-run theorem.

## Replay

Add `bulk-one` and `bulk-run` to the [unit bundle](../unit/README.md).
From the CPU proof directory run

```sh
sh bulk-run/replay.sh
```

The script stages independent sources with all preceding patches.
It accepts the same `--proof-only` flag for hosts where Python fixture
checks run separately. To test rejection, in a disposable copy change
the write in `Loops.wrap` from `dst` to `src`. Its proof then has the
wrong type at the destination.
