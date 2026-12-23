# Reading into a caller-owned buffer

The fixed ELF SHA256 is `3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866`. The acceptance claim here is a conditional proof for its actual read stub. Of the 76 candidate paired restores, write and report are discharged, read needs a matched caller for every visit, and 73 other restore sites remain open.

## Shared argument

In `rattle/compiler/backend/refinement/function/src/Simulation.antt`, the `by_routine` case of `Reaches` provides `IsCall`. Its `in_sync` and `stack_is_free` fields give `CallStart.enters_frame`. The incoming frame top comes from the processor convention. For suspended caller bytes at or above that top, `Proofs.Frame.InFrame.keeps_callers` can preserve a word. Inside the active routine the saved word can be *below* its incoming top. `CallStart.caller_private` then uses the separate stack privacy rule. `CallStart.excludes_filled` transports that exclusion through a change to the thread memory so long as the projections of the live stack blocks agree.

`ReplyFootprint.waiting` works with an arbitrary processor and MappingBudget. From `CoreAt` and an actual waiting transfer it obtains the matching local, a `HoldsBuffers` witness covering the entire destination and the well-formedness of its memory. As in `Steps.Calling.could_get_reply`, a row's legal empty answer witnesses the option to reply now. `Moves.defined_of` supplies definedness from the reached source safety proof. `SyncLaws.on_fill` and `SharingLaws.plain_laws` supply the memory witnesses. The result imposes no restriction on the actual future reply. This argument needs no claim that source code cannot spawn a thread. The current process premises still require the common MIR declaration target called `x86_64`. The AArch64 declaration target in `Convention.aarch64_linux` reduces to it. The native page size, convention and mapping budget retain their separate parameters.

## Actual ARM instructions

`RuntimeFrame.slot_in_frame` uses the AAPCS64 argument convention, a 16-byte minimum room for the runtime call, and a pre-index pair push. It proves all eight addresses fall on the stack with the last byte immediately below the incoming top. `ReadOwnership.from_core` identifies X1 and X2 from the actual transfer in `MatchesAt` and derives the eight-byte exclusion from the waiting footprint. The ambient frame and overflow policy remain parameters.

`ReadSplice.restore` takes a matched waiting state, the native prefix invariant `Tracked`, and the `Entered` witness from the caller, its send and the actual three entry instructions. It proves the word at the MOVZ at 0x4383b0 is the incoming link, proves destination separation at the SVC, and obtains a valid continuation at 0x4383b8 after every running kernel reply. Every successful paired load there restores the exact X30 of the shared entry registers. It assumes no value for X30 and no specific read count. `SavedRead.through_setup` reuses the frozen instruction fetches and paired save. `SavedRead.on_reply` handles short reads, EOF and errors. The native transition proof supplies its own intact-mapping facts after entry. `watch.patch` exposes the existing actor lookup as public without altering its proof.

## Open implementation gates

1. `VisitedRead.Visits` must hold for every matched waiting read reached from a legal launch. Its witness includes an entry reached at a ready thread, exact entry registers, `IsCall`, stack block agreement through send, a matching send poststate, the three entry steps and `MatchesAt` plus `CoreAt` at the waiting request. This is a local existence proof. It does not require the supplied entry prefix to be a literal initial segment of the supplied waiting prefix. The weaker `ReadOwnership.ReachedCalls` suffices if the simulation retains the incoming call top and the projection directly. Neither coverage predicate has been proved. Three individual paths in the earlier checkpoint provide no universal caller coverage.
2. Capture `IsCall` where `Reaches.by_routine` is consumed. Carry its stack bound through `threads/src/Proofs/Solo/Systems.antt` at `row_plan`. The `on_send` witness in `threads/src/Proofs/Steps/Calling.antt` at line 387 already has `may_become.same_stack_blocks`. Its result type `HasRequested` at line 336 drops that fact. Keep this projection across the transition to `IsWaiting`. Exercise the new fact on a reached successful, empty and failed read with exact SP and X30, checking a moved caller frame without a change to the shared proof.
3. The ARM adapter `refinement/src/A64SysRoutine.antt` in the inspected source requires `only_write` at line 50. The read dispatch in `A64SysRead.antt` is a separate service proof. A linked read routine proof, caller validation and reachability still have to instantiate the waiting witnesses. The host page size in `VisitedRead` is K64. Select the corresponding verified mapping budget and 16-byte call-room bound in the final instance.
4. `VisitedRead.linux_from_entries` composes the visit witness with the 73 remaining native restore obligations to derive `NoReachedLinuxThreadSvc` for all prefixes. It uses the native graph, register tracking and low-32-bit classifier. A proof of `Visits` must not depend on this no-attempt conclusion. The other restore obligations are unchanged from the prior checkpoint.

## Replay on the cluster

The bundle is self-contained relative to the recovered source and the installed compiler, dependency exporter and stock kernels. It keeps the earlier 55 statement hashes and adds 19 named roots. The cold replay checks the 74 statement hashes and exact object manifest. Native nat, char and string extensions are enabled. No axiom allowance is passed.

```sh
work=$(mktemp -d /scratch/read-entry.XXXXXXXX)
bash reproduce.sh /scratch/zip-proof-recovery-98b1e766/source "$work/run"
bash entry-negative.sh "$work/run"
```

Both stock kernels accepted 23,389 items in 827 modules and all named roots reported no axioms. The object manifest SHA256 is `109b017ff6c60b87682f209a496c5781c91c86d4037e1988d783bce3527d1fd4`. The mutation changes the claimed frame delta to minus 32 bytes while leaving the actual ELF alone. The source checker must reject `SavedRead.through_setup`. The previous bundle's MOVZ mutation and other tests remain available separately.

The independent cold replay elaborated all 1,286 imports and reproduced every statement and the entire object manifest. See `receipt/cold.log` and `receipt/negative.log`.
