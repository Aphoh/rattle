# Fast caller through distance-one return

[GraceZipFullCaller.compose](src/Lib.antt) starts at the optimized
`rt_f27` dispatch guard with distance one and a run longer than one.
It reduces the actual thread to a pending `rt_f26` call, takes its
call step, composes the applicable callee body, then returns to the
original MIR continuation. The `Back` postcondition retains the exit
witness and the caller's frame list.

The caller supplies the dispatch locals, guard position and the
[short](../unit/README.md) or [long](../bulk-full/README.md)
callee entry facts. These cover lengths 2 through 15 and lengths
starting at 16. No loop effect or final memory is assumed. Deriving
all callee-entry facts from an earlier point in the caller remains
a separate task. The native caller setup and resume are in the
[caller bundle](../caller/README.md).

Add `caller` and `caller-full` to the bulk-full bundle and run
`sh caller-full/replay.sh` from the CPU proof directory. This checks
both MIR quotations and stages an independent replay of the proof.
