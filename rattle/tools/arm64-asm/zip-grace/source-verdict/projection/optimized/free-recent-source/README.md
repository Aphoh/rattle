# Exact free-recent optimizer certificate

The generated proof certifies `heap::local::free_recent`, item `0x030190cd36dfe381`, linked symbol `rt_f71`. This adds one exact row to the previous 9/80 slice, leaving 70 outstanding row proofs. All inputs and helper lookups are taken from the exact compacted program and the slice's existing `picked` instance map.

The certificate checks four generated steps.

1. Inline helpers `0x90c6dca5cc30eaec` and `0xdd6a0aa85e4b10f0` at their actual source arguments and preserve all other calls. The compacted source has 14 statements counting nested control. The inlined draft has 40.
2. Propagate known operand and address facts through nested fields and array elements. The checker verifies fact retention across writes and the join after each conditional. The resulting loads and stores address the same elements.
3. Move the active loop body into the continuation after the guard. The other branch still exits at depth 1. A negative test replacing that exit with an empty branch rejected the guard proof and its dependent exact certificate.
4. Erase 15 dead local slots, some with multiple defining instructions, and check the 13 surviving local placements. The resulting 23 statements are exactly those of the recorded optimized body.

The reusable guard classifier finds 23 syntactic candidates among the 71 rows open before this change. It records comparator kinds and exact IDs in `coverage.tsv`. Each other candidate still requires its own exact derivation, including any inlining, propagation, or additional control changes.

`ZipFreeRecent.Finish.through_recent_slice` composes source transport with the 70 outstanding exact optimizer-row proofs and the existing source-refinement premises. This is a MIR certificate. Native correspondence and the ELF-level behavior remain separate obligations.

## Replay

Run on Linux cluster CPUs with stock verifier tools, GNU shell tools and Python. The stock mode uses the sealed conditional closure below. The source mode requires the prepared Grace tree used by the 8/80 provisional transport replay and the work directory of the prior **9/80 TLS source replay**. Use a fresh work directory for each command.

    ANTT_CORE=/path/to/antt-core bash replay.sh stock /scratch/fresh-free-recent-stock
    ANTT=/path/to/antt ANTT_CORE=/path/to/antt-core EXPORT_CLOSURE=/path/to/export-closure \
      bash replay.sh source /scratch/fresh-free-recent-source /path/to/prepared /path/to/prior-tls-source-replay

Both modes compare the root statement hashes and canonical dependency digest. The source mode also regenerates the three AnTT modules and compares their bytes. See `receipts/` and `tools.sha256`.

The optional pre-exported closure is available in the original
portable archive. Its hash is in `optional.sha256`. The source mode
rebuilds the closure from the pinned source inputs.
