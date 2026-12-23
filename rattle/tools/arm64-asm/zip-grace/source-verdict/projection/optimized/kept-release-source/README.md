# Exact kept-allocator release optimizer certificate

The exact optimizer row for `heap::alloc::kept::release` (linked symbol `rt_f82`, selection ID `a0335f2393448e51`) relates `ZipGraceOptimizer.Mir5.item478` in the frozen compacted program to `ZipGraceCompleteMir.Mir1.item5` in the recorded `picked` instance table.

The generator emits two `Copying` passes. The first checks four original helper lookups and the second checks three newly exposed original helper lookups. For an inlined helper that returns early, the checker verifies the allocated inline block, the assignment to the call result, and the return’s conversion to an exit at the correct block depth. The remaining call is the previously certified `heap::vacant::reset` at ID `cbf8c1f96859ff98`. The copying relation checks that this call targets the same picked callee.

A propagation pass checks operand and address substitutions with facts preserved across block and loop exits. It proves the reusable `address_of(deref p)` fold from the denotation of a successful pointer read. The resulting MIR uses the exact existing non-null address temporary expected by the recorded post function. The control pass moves the continuing loop arm past its exit guard. The last copying pass joins one temporary assignment, removes 31 dead local slots, and checks all 30 surviving local placements and the exact post body. Mutating the early-return exit inside its inline block from depth 0 to depth 1 rejects both the rearrangement and the final copying proof.

The guard classifier found 21 candidates among the 68 rows open at 12/80. The aggregate transport now has 67 exact optimizer-row premises and the previous source-refinement premise. This certificate concerns MIR optimizer correctness. The ELF track retains its own correspondence and thread-exclusion obligations.

## Replay

Run on Linux cluster CPUs with the pinned verifier binaries, GNU shell tools and Python. The source run needs the prepared Grace tree and the successful 12/80 conditional source-replay directory.

    ANTT_CORE=/path/to/antt-core bash replay.sh stock /scratch/new-kept-release-stock
    ANTT=/path/to/antt ANTT_CORE=/path/to/antt-core EXPORT_CLOSURE=/path/to/export-closure \
      bash replay.sh source /scratch/new-kept-release-source /path/to/prepared /path/to/12-of-80-source

Both modes verify the canonical receipt. The source mode regenerates and compares all AnTT modules and the classifier report byte for byte. From an independent successful source replay, run `python3 generator/negative.py` and then `antt check` on the resulting `negative` directory to reproduce the rejected exit mutation.

The optional pre-exported closure is in the portable archive. Its
archived hash is in `optional.sha256`. Source mode reconstructs the
closure from the pinned proof inputs.
