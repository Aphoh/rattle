# Exact sweep-if-due optimizer certificate

This certificate checks `heap::local::sweep_if_due` (linked symbol `rt_f35`, selection ID `46e00326a372a08c`). The source is `ZipGraceOptimizer.Mir4.item383` from the frozen compacted program and the exact post is `ZipGraceCompleteMir.Mir2.item28` from the recorded `picked` table.

Three copying passes inline the original update and replenishment helpers, three occurrences of the wrapping-add forwarding helper, and three occurrences of its arithmetic callee. One helper returns early. The existing block-exit generator checks the inline block, the returned result assignment, and that the new exit remains inside the caller’s surrounding branch. The propagation pass proves each direct field address replacement and argument alias using the existing rules. The final copying relation drops 24 dead alias/local slots and checks 22 surviving placements and the exact post body. The assembly of these steps reused the checked kept-release proof rules.

The aggregate now carries exactly 66 unresolved optimizer rows and the previous source-refinement premise. The negative source replay changes the early-return exit depth from 0 to 1, causing rejection of the independent control proof and exact certificate.

Run on Linux cluster CPUs with the pinned verifier tools, GNU shell tools and Python. Source replay uses the prepared Grace tree and the successful 13/80 conditional source replay.

    ANTT_CORE=/path/to/antt-core bash replay.sh stock /scratch/new-sweep-stock
    ANTT=/path/to/antt ANTT_CORE=/path/to/antt-core EXPORT_CLOSURE=/path/to/export-closure \
      bash replay.sh source /scratch/new-sweep-source /path/to/prepared /path/to/13-of-80-source

The source mode checks byte-for-byte generator output and reproduces the canonical stock-kernel receipt. Run `python3 generator/negative.py` from the independent source replay and then `antt check` on the resulting `negative` directory to reproduce the rejection.

The optional pre-exported closure is in the portable archive. Its
archived hash is in `optional.sha256`. Source mode reconstructs the
closure from the pinned proof inputs.
