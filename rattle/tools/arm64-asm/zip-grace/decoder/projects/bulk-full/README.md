# Full long distance-one body proof

[Bridge.simulate](src/Bridge.antt) proves the shared
`RattleFunction.Simulation` with goal `IsExit` for the pinned
`rt_f26` call at distance one and every run of at least 16.
[Bridge.ready](src/Bridge.antt) discharges `LoopsReady` from
[the checked prefix](../bulk-open/README.md). There are no final
state or loop execution premises.

The input is [Bridge.Entry](src/Bridge.antt). It uses the existing
[bulk Entry](../bulk-run/src/Bridge.antt) for the MIR, ABI, code
placement, memory window, room, initialized seed and numeric bounds.
It also requires clean incoming text history, a destination at or
above the end of the text range, and outer and inner pair layouts of
at most 128 bytes with alignment 8. Both inner sizes must be positive.
These are sufficient conditions on the calling state. A whole-program
proof still needs to derive them at the actual call.

## Proof structure

- [State](src/State.antt) tracks the initialized prefix and its entire
  frame, preserving the original values and provenance outside the
  prefix. It also tracks a seed read, every destination write and
  protection of the executable text.
- [IO](src/IO.antt) proves variable-length loads and stores on the
  current live block. [Transfer](src/Transfer.antt) handles a full
  iteration including fresh stack slots, arbitrary skipped IDs,
  matching releases, and the step back to the loop head.
- [Frame](src/Frame.antt) and [Space](src/Space.antt) justify reuse of
  private locations at entry SP minus 640 and minus 256. Neither
  conflicts with the outer scopes or the 16-byte seed array.
- [Loops](src/Loops.antt) proves the recursive memory obligations.
  The first loop reads the initialized array, while the second
  reads from the prefix already written. Each transfer is bounded
  by that prefix, the bytes remaining and the MIR's 8,208-byte limit.
- [Array](src/Array.antt) and [Pop](src/Pop.antt) account for the
  four outer releases, including the encoded payload in the dead
  array block. [Run](src/Run.antt) connects both loops to the
  actual final return and [Bridge](src/Bridge.antt) derives the
  pointwise memory and access facts used by the native proof.

## Replay

Add this directory to the [bulk-open bundle](../bulk-open/README.md)
and run `sh bulk-full/replay.sh` from the CPU proof directory.
The runner stages a separate project and invokes both kernels.
The `--proof-only` mode requires separate MIR and ELF fixture checks.

For a negative test, change the offset in `State.write` from
`i` to `i + 1` in a disposable copy. Both bounds of the extension
proof fail.
