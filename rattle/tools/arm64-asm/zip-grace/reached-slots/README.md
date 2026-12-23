# Reached cleanup slots for the direct map continuation

The shared source proof is in `reached-slots.patch`. It applies at the repository root over the map-refusal snapshot whose `Stubs.antt` already has `AdvisesOnPagesAt` and whose `DoesAt` still selects `DoesMap`. The patch changes eight files under `rattle/compiler/backend/refinement/threads/src/Proofs`. It leaves `Build`, `Stubs`, the native implementations and all frozen ELF bytes unchanged. `src/Lib.antt` is a separate width regression project.

## Results

* `Steps.Observed.observed_empty_at` at line 30 requires a reached source state through `StaysSafe`, matched `BalancesAt` and `PlainLaws`, a proof of `¬ MaySpawn (source_in build)` and an index below 2. It is independent of the target equality, page budget and instruction set. A kept slot would witness more than one source thread via `has_spawned`. The source history and no-spawn law bound this count by one. `sees_slot` relates the resulting clear flag to the task's buffered observation.
* `Steps.Observed.observed_empty` at line 74 supplies the accounting and observation premises from `InsideAt`. This convenience wrapper inherits the existing `Premises.is_x86` field on MIR declarations. `observed_empty_executes` takes any guarded lock and produces the actual atomic `Executes`, proving the final word is zero and handing the restored private byte view with the new registers to `IfEmpty`.
* `Protocol.takes` at line 468 supplies one extra implication to its existing body. Whenever no source spawn is reachable the observed slot must hold zero. `Steps.Keeping.takes_alone` proves this at the observation. The old `Solo.Slots.by_taking` ignores the extra fact. `by_taking_empty` at line 90 uses it to admit only zero-valued outcomes to `if_locked`. No additional constructor or platform case is needed.
* `Solo.Inside.making_room_empty` at line 326 handles index 0 and then index 1. Each lock step has its own reached guard. `making_room_at` at line 359 also handles the legacy 4096-byte path with arbitrary valid slots.
* `Solo.Routines.direct_map_plan` at line 96 handles the direct branch of `DoesMapAt` for each grant and each negative reply. `ReachedSlots.direct_map_plan_64k` checks its use with a 65536-byte `Given`, the direct stub contract, well-formed calling state, actual MIR call and all caller continuations. It requires a proof excluding source spawn. `map_plan` reuses the same direct proof at 4096 and retains the existing advice case.
* A clean check accepted 8,561 declarations across 420 modules. The stock new and proved kernels checked the exact 8,461-item closure of the 13 named roots in `roots.txt`, including the existing shared `threads_are_correct`. Every named root reports no axioms. The trusted native extensions are nat, char and string. The recorded raw stock log SHA256 is `2626fbe6e777d084e8cea21c217af2876eeb9e78bbb5ff2a3e5c41b066ecc17f`. Replaying the archive using the recovered source reproduced the closure object manifest and all statement hashes. The negative test substitutes the width equality for the no-spawn branch and checks the resulting 4096 versus 65536 type error.

## Boundaries

These are conditional source and protocol results. The legacy `Keeping.takes_alone` currently consumes `Inside` at 4096. The reached lemma itself uses `InsideAt` for any budget. The full 64 KiB process loop, native entered stub and loader, evidence that the frozen source has no reachable spawn, and native pre-dispatch exclusion of all thread-creating attempts remain separate obligations. The shared regression here does not include a fresh x86 ELF instance.

For direct mapping, select `direct_map_plan` with the left alternative of the checked `DoesMapAt` and the right alternative of its page/no-spawn condition. Connect that evidence to the reachable stubs table and the actual process proof. An unsupported advice branch must be ruled out by the actual stub proof. `Stubs.DoesAt` at line 512 still selects the legacy `DoesMap`.

For wide advice, `Stubs.AdvisesOnPagesAt` needs `address % host_page ≡ 0`. `Protocol.GetsPages` at line 242 supplies only modulo 4096. Carry both proofs from `Steps.Pages.follows_grant_at` lines 168–239 through the success continuation and its widening rules, or pass a host-page-indexed continuation with 4096 specialization. The existing grant supplies the host fact as `aligned` and derives the source fact as `aligned_source`. Handle advice refusal via `making_room_at` and check the concrete advice service and all resume paths. The direct proof needs no advice grant premise.

## Reproduction

Run from the extracted bundle on the CPU worker. The source argument provides the sibling project dependencies. The script unpacks the pinned threads base into a new private directory, checks both source manifests, applies the patch and generates mounts. It runs the source checker, exports the exact root closure, then runs the unmodified stock checker in both kernels and compares all hashes. It never writes to the source argument.

```sh
work=$(mktemp -d /scratch/reached-replay.XXXXXXXX)
bash reproduce.sh /scratch/zip-proof-recovery-98b1e766/source "$work/run"
bash negative.sh "$work/run"
```

Only the closure export uses the dependency exporter. The environment variables `ANTT`, `EXPORT` and `CORE` may point to matching tools. See `receipt/tools.sha256` for the worker binaries. Preserve the original tracked project name when applying the patch to the shared tree.

