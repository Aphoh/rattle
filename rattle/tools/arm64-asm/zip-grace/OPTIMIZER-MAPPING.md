# Shared MIR optimizer accounting

The patch makes `RattleMirOptimizer.Proofs.Optimized.optimizing_composes_at` quantify over one `MappingBudget`. Both runs use that same budget. Requested pages, thread stacks, accumulated usage, and refused map and thread counts all use the page-aware definitions. The proof preserves the fair-run clock by the original splicing argument. No changes to the per-function rewrite judgments or their proofs are needed.

`RattleBehavior.Behavior.ExplanationAt` and `AllowsAt` expose the budget on the MIR side. `RattleInstances.Proofs.{FromMir,ToMir}.explanation_at` transport it to and from the instance machine. The shared optimizer theorem uses the original safety premise and the same `AreDerived`, `HasNoIds`, and `CallsIgnoreIds` conditions. The 4 KiB `Explanation`, `Allows`, `OptimizingComposes` and `optimizing_composes` APIs remain available. The internal usage and simulation helpers now take an explicit mapping.

At the fixed capture, `grace_mapping maximum` sets `page_bytes = 65536` and `max_request = maximum`. This does not select or prove a platform-wide request cutoff. The native-to-MIR bridge must supply the same limit. `Result.size_buckets` checks both page geometries on a refused 17,544-byte map. The 4 KiB ledger counts 20,480 bytes. The 64 KiB ledger counts 65,536 for a cutoff of 17,544 and nothing for 17,543.

| Theorem | Scope |
|---|---|
| `ZipGraceOptimizer.Single.drop_preserves_64k` | Exact isolated replacement in the captured source. Initial program safety implies safety of the replacement and reflection of allowed behavior. |
| `ZipGraceOptimizer.Result.optimized_mir_preserves_64k` | Actual full optimized target. Requires the existing candidate instance map and remaining 634 derivations, plus initial safety. |
| `ZipGraceOptimizer.Result.optimized_mir_preserves_at` | Same conditional target theorem at an arbitrary mapping budget. |

Apply the replay diff from one directory above `zip-grace` after copying in `delivery/zip-grace`. The replay applies `shared-optimizer-mapping.patch` immediately after preparing the original and optimized quotes. Check both kernels with no extra axioms. The focused list is in `names.txt`. The fixed source and ELF are unchanged. These proofs do not establish a whole native execution or ELF behavior refinement.
