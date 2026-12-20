# A shared-model simulation of the zero-run branch

[GraceZipZero](src/Lib.antt) handles the branch with zero run,
`1 < distance < 32` and `distance ≤ end`. Its result is the
`RattleFunction.Function.Simulation` for such a call, also directly
available as `Reaches IsExit`.

- [Source](src/Source.antt) uses the
  [complete captured function](../mir26/src/Mir.antt).
  The MIR executes its frame and table reservations, computes the
  stop, takes the near branch, leaves the loop on its first test and
  returns the end. No storage is opened in this branch.
- [Untouched](src/Untouched.antt) uses the instruction footprint to show
  every byte represented in a real MIR block is fixed throughout the
  native run when the initial access history is empty.
- The entry adapter and exact-access proof then run the actual linked
  instructions, restore the caller's stack and saved registers, and
  establish the function's return and memory relation.

The explicit premises include the AArch64 target, placement and function
identity, a direct empty generic instantiation, successful term and layout
checks, typed arguments, entry ABI and available stack, an empty history,
the slice occupying two AAPCS64 words, window size and separation of the window
from private frame and caller bytes. The window value is arbitrary subject
to entry typing. [Args.scalars](src/Args.antt) recovers end, run and
distance from X2–X4 by the shared calling convention. The entry PC
follows from placement of the routine and the framework's `IsEntry`.
No element is dereferenced here. The theorem is a
path-specific simulation. A zero run is a boundary case of the helper's
contract. This theorem does not claim the fast decoder emits zero-length
matches. Proving all source paths, connecting the actual
caller to these premises and deriving arbitrary-call `Implements` remain open.

The [decoder replay](../../README.md) applies the access refinement,
checks the quoted MIR against the pinned capture, and replays both kernels.

The clean replay checked 942 modules and 61,666 items with both kernels.
Changing the MIR loop comparison from `lt` to `le` fails at
`GraceZipMir26.Empty.empty`. The independent capture check also rejects
the changed quote.
