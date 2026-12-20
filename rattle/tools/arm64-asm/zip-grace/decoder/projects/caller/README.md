# Fast decoder dispatch to output::repeat

At the two guards inside `rt_f27`, the optimized MIR tests whether the
run is at most the smaller of the distance and 32. On that branch the
decoder copies 32 bytes inline. Otherwise a distance below 32 selects
`rt_f26`. This proof covers the helper branch, so the run exceeds the
distance. In particular, a near match here can need multiple copies.

## What the proof checks

- [Code](src/Code.antt) checks each of the 75 instruction words at
  `0x421478` through `0x4215a0` against the pinned ELF. The
  [setup](src/Setup.antt) steps start at the first compare sequence,
  evaluate both guards and take the BL at `0x421598`. The two-word slice
  is spilled at SP+504 and SP+512. The entry PC is `0x420728`, LR is
  `0x42159c` and X0 through X4 hold pointer, size, end, run and distance.
  [Call.invoke](src/Call.antt) discharges the native helper contract
  using only pre-dispatch facts. [Resume](src/Resume.antt) stores X0 at
  SP+496 and branches to the join at `0x421714`.
- [Native.execute](src/Native.antt) composes all those steps with both
  linked helper arms. At the join the result slot contains end plus run.
  X19 through X29, the stack pointer, vector registers other than V0,
  thread pointer, OS state and permissions are preserved. Memory cells
  outside the 768 bytes below SP, SP+496 through SP+519 and the run plus
  31 destination bytes are preserved. [Native.written](src/Native.antt)
  proves the `copy_back` result, including overlapping source and
  destination, for every distance from 1 through 31 on this path.
- [quote.py](quote.py) checks the complete optimized `rt_f27` capture by
  SHA-256 and reconstructs [the subtree and local types](src/Mir.antt).
  [Dispatch.route](src/Dispatch.antt) uses the shared denotation to
  produce the call node with the exact slice and three scalar arguments.
  [dispatch_repeat](src/Lib.antt) combines this with the native theorem
  and proves that returning the native slot value to the MIR continuation
  writes local 165 and takes Exit(0).
- [Thread.compose](src/Thread.antt) starts with the native CPU at the BL
  target and MIR at the guards. It takes the real call step, invokes the
  [shared near-arm proof](../multi/src/Bridge.antt) and takes the
  return step to the caller with the previous frame list. Its
  `Reaches` goal retains the shared `IsExit` witness and resumes the
  actual continuation with that witness's result. This proof covers
  distances 2 through 31. The shared contract leaves that result
  abstract. `Thread.returned` simplifies the continuation on any
  unsigned 64-bit result.

## Remaining premises

[Before](src/Lib.antt) includes [Ready](src/Call.antt) and
[Live](src/Dispatch.antt). The caller must establish the PC, intact
text, stack and register setup, access rights, separation of spills
and private stack from the window, 64 bytes of slack, valid match seed,
guard bounds and correspondence of the five live MIR locals to the
native registers and slots. The aggregate type of the window and its
encoding must be valid in the caller context.

The shared composition additionally needs [Entry](../multi/src/Bridge.antt)
at the helper and the enclosing MIR continuation. `Thread.entry`
reduces its entry-state component to a shared ABI `IsCall` premise.
Lifting the native guard and resume steps into the shared state,
proving those entry conditions from earlier decoder work, and the
shared distance-one path remain open. This is a conditional caller
slice, short of full `Implements` for either function.

The [decoder replay](../../README.md) checks the captured MIR against
its pinned hash and replays the caller proof in both kernels.
