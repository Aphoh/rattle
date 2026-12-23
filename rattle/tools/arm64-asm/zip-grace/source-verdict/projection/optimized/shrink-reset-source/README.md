# Exact vacant-allocator optimizer certificates

Both stock AnTT kernels check two additional rows against the frozen compacted program and the recorded post-optimization instance table.

| Exact item | Source name | Linked symbol | Original declaration | Captured post |
|---|---|---|---|---|
| `ff05195265777c72` | `heap::vacant::shrink` | `rt_f49` | `ZipGraceOptimizer.Mir4.item448` | `ZipGraceCompleteMir.Mir2.item18` |
| `cbf8c1f96859ff98` | `heap::vacant::reset` | `rt_f42` | `ZipGraceOptimizer.Mir4.item446` | `ZipGraceCompleteMir.Mir1.item6` |

The generator reads both original and optimized terms. Each exact `Row` checks the selected optimized lookup and supplies its `Derived` witness. The first pair of copying certificates obtains shrink’s four helpers from original compacted lookups. It inlines detach and release, then the address and unmap helpers that release exposed. Propagation follows operand and first-field addresses, the control proof moves the continuing loop arm past its exit guard, and a final copying certificate eliminates 15 dead locals and checks the 23 surviving placements.

Reset inlines the checked optimized shrink through a closed offer whose ID and function equality must match the shrink witness. The propagation proof retains a parameter alias across the loop only when its local and all operand dependencies are unwritten by the loop. The final copying certificate removes three dead locals and checks the 23 surviving placements against the captured reset body.

The guard classifier found 22 syntactic candidates among the 70 rows open at 10/80. Shrink was one of the 22. Reset was selected because its post body embeds the optimized shrink loop and its original body calls shrink. The classifier is a search aid. The exact relations and both kernels establish the two certificates. Mutating the proposed shrink body’s guard exit from depth 1 to depth 0 causes AnTT to reject the control proof and both dependent exact-row conclusions.

`ZipShrink.Aggregate.through_shrink_reset_slice` composes these rows with the prior 10 proofs and retains 68 exact optimizer row premises and the prior source-refinement premise. Native MIR-to-ELF correspondence and ELF-level behavior are separate obligations.

## Replay

Run on Linux cluster CPUs with the pinned verifier binaries, GNU shell tools and Python. The prepared Grace tree and prior 10/80 source replay are required for source mode. Use a fresh output directory.

    ANTT_CORE=/path/to/antt-core bash replay.sh stock /scratch/new-shrink-reset-stock
    ANTT=/path/to/antt ANTT_CORE=/path/to/antt-core EXPORT_CLOSURE=/path/to/export-closure \
      bash replay.sh source /scratch/new-shrink-reset-source /path/to/prepared /path/to/10-of-80-source

The source replay compares all regenerated AnTT modules and the classifier report before checking and exporting the closure. Both modes compare canonical receipts. The stored closure checks 20,950 items with 14 named roots and no named-root axioms. To reproduce the negative test after source replay, run `python3 generator/negative.py` from that source directory, then run `antt check` on the resulting `negative` directory and require rejection of `hoist_guard` and `finish`.

The optional pre-exported closure is in the portable archive. Its
archived hash is in `optional.sha256`. Source mode reconstructs the
closure from the pinned proof inputs.
