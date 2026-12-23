# Reached return and syscall evidence

The conditional result is `ReachedNative.Prefix.linux_from_launch`. For a launch satisfying `launchOk k64 image l` and a proof of `ReachedRestores (startProcess k64 image l)`, it proves the original `ZipGraceNativeAttempts.Trace.NoReachedLinuxThreadSvc` on every process prefix. This rules out both 220 and 435 in the low 32 bits of X8 at each ready thread's SVC prestate, including unserved and refused calls. No fairness, kernel refusal or completed-run hypothesis is used. `attempts_from_launch` also proves the existing `NoCloneAttempts` predicate and a singleton thread count on every prefix.

## Scope of the open premise

`src/Prefix.antt` lines 24–43 use the original `Slots.via_frames` rule with prefix reachability as the extra invariant. The local proof obligation is `Slot step` at each actual prefix with its preceding `Single` and `Tracked` facts. The checked induction derives those preceding facts from launch and earlier restore certificates. The caller does not supply one-thread safety for future states.

`Slot` is trivial except at CPU instruction steps, where it expands to `GraceZipLinkRegister.LinkFlow.RestoreOK`. At a successful post-indexed paired load of x29/x30 from SP, the 64-bit saved word at SP+8 must satisfy `Landing`. This consists of a checked BL return and the normal phase predicate. The open argument must derive this for all reachable qualifying loads. An ordinary RET requires no extra assumption. `GraceZipReturnSlotSyscalls.ActiveFrame.activate`, `carry`, `load` and `discharge` give existing frame hooks. A native epilogue proving the saved-word equation can use `load` directly.

The exact ELF diagnostic lists 76 applicable paired loads among 38,206 selected words in 49,152 aligned executable words. There are 74 offsets of 16, one of 32 and one of 128. The inventory is a diagnostic and supplies no proof that dynamically read words have appropriate contents. `low32.patch` adds only one range field to `GraceZipWholeSvc.Safe.SafeCode`. The projection of `fallthrough_svc_number` already identifies X8 with a MOVZ immediate. Its 16-bit bound justifies the low-32-bit argument. Earlier full-width tests alone allowed high-bit aliases.

## Control graph and signals

`src/Masks.antt` proves `member pc ≡ active_pc pc` at every natural address, using 24 checked blocks of 2,048 aligned words and the two predicates' common domain. The exact GraphSet source is included with SHA256 `95de227870bcfe21f8ce288d624b25ebcbcbe6124ce2891b500b84ac5b76b85f`. `Targets.ret_is_active` yields `CallReturn`, graph membership, and exclusion of listed SVC entry at a reached RET. `Targets.pc_active` covers the full prefix. `Targets.x8_bound` proves the range at each fetched SVC. The checker also replays `all_svc_words_use_zero_immediate` and `process_trace_keeps_frozen`.

The host relation has external kill, ignored and fatal signal transitions. It has no transition into a user handler. To justify that restriction against the actual loader and stubs, track that every handler is default or ignored. `Load.initHandlers` establishes this before startup. For the sole covered rt_sigaction site (0x4104ec) prove the reached register setup via the straight path from 0x4104d4 and absence of ingress into its interior by branch, return or resume. The linked launch proof already supplies `PipeTrap`, `installs_sigpipe`, `PipeInstalled.old_handlers` and `action_is_frozen`. Preserve the remaining dispositions through every other service. No separate total host-coverage or signal-disposition theorem is claimed here.

## Reproduction

The bundle includes the patch to the existing whole-SVC source project, the three new modules, an exact GraphSet snapshot, before/after hashes and stock receipts. It requires the recovered sibling projects and a fresh destination. The original source tree remains untouched.

```sh
work=$(mktemp -d /scratch/native-return-replay.XXXXXXXX)
bash reproduce.sh /scratch/zip-proof-recovery-98b1e766/source "$work/run"
bash negative.sh "$work/run"
python3 inventory.py /scratch/fixture/decompress "$work/run/GraceZipWholeSvc/src/Mask.antt"
```

The source check imports 930 modules into the isolated cache. The exporter selects the exact dependency closure of all 17 named roots. Both stock kernels check 14,872 items in 548 modules with native nat, char and string support. All 17 roots report no axioms. A fresh replay reproduced the identical object manifest (`8959b082915e0d28b79c0811436e7d4d1a05ebd86426274f452040f658e83bdb`) and root statement hashes. The negative check clears the initial entry membership bit and must fail at `Masks.check0`. Override matching tools as needed via `ANTT`, `EXPORT` and `CORE`.

