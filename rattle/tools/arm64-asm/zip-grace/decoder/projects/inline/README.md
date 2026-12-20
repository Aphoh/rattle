# Fast decoder inline match

[Bridge.inline](src/Bridge.antt) proves a shared `RattleFunction.Reaches`
from the two comparisons inside the pinned `rt_f27` to the common
join at `0x421714`. The guard selects this arm when the run is at most
the smaller of the distance and 32. Both comparisons of distance with
32 are covered. This arm bypasses `rt_f26`.

## What is checked

- [Guard](src/Guard.antt) starts at `0x421478` and follows the selected
  branch to `0x4214b0`. The [caller plan](../caller/src/Code.antt)
  and [pair fetch proofs](src/Linked.antt) check the linked words.
  The selected path executes 50 instructions. It uses a 32-byte
  snapshot at SP+440 so the source and destination may overlap.
- [Native](src/Native.antt) proves that all 32 bytes at the destination
  match the original source, while only the logical run contributes to
  the new cursor. The output prefix through the new cursor is exactly
  `copy_back` on the old prefix. The native code preserves SP, X19–X30,
  vectors, relevant processor state, and all memory cells outside the
  96-byte SP+408 spill region and the 32-byte destination.
- [Dispatch](src/Dispatch.antt) reduces the captured optimized MIR to
  the actual scopes, load, decode, encode and store. [Run](src/Run.antt)
  executes this sequence in the shared machine. The two scope pairs
  permit intervening skipped IDs and reuse the same two stack slots.
  The continuation receives the actual updated locals, including
  local 165 set to end plus run, via Exit(0).
- [Rights](src/Rights.antt) derives processor read, write and text
  protection facts from the MIR history and entry frame.
  [Agreement](src/Agreement.antt) proves that after native execution
  every visible byte agrees with the updated MIR memory. The single
  shared theorem carries the exact return thread, restored frames and
  tables, final processor witness, cursor, and `copy_back` result.

## Remaining premises

[Common.Entry](src/Common.antt) assumes the CPU and MIR at the guard,
live locals and pointer correspondence, initial memory agreement,
a private aligned 768-byte frame region, two available MIR stack
slots, the concrete 32-byte aggregate layout, a live writable
window, and initialized bytes throughout the source snapshot.
The window is separate from the frame with 64 bytes of slack after
the logical run. The seed, 64-bit bounds and guard must hold, the
incoming touch history must protect text and the destination must
lie above text. Private stack storage may contain arbitrary bytes.

The proof starts at this inner dispatch. It leaves derivation of these
entry conditions from earlier decoder execution and continuation past
the join to the enclosing proof. Runs exceeding both the distance
threshold and the inline copy limit take other arms.

## Replay

Add this directory to the [caller bundle](../caller/README.md).
Run `sh inline/replay.sh` from the CPU proof directory. The script
stages an independent tree, checks both optimized MIR quotations and
runs both kernels. With `--proof-only`, run the quote scripts and
external repeat check separately.

Two negative tests can be run in disposable copies. Replacing
`0xa9004590` with `0xa9004591` in [Linked](src/Linked.antt) breaks
both paired-store fetch proofs. Changing the update to local 165 from
end plus run to end plus distance in [Dispatch](src/Dispatch.antt)
breaks the MIR reduction.
