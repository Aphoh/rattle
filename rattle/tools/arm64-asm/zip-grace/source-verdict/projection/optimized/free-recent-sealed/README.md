# Sealed original-source theorem with ten exact optimizer rows

This delta imports the successful 9/80 sealed replay and adds the three proof modules for the exact `heap::local::free_recent` row (`rt_f71`). It does not replace any prior modules. The 4,585 prior object files are checked against the previous manifest before replay. The additional 87 kernel items are reported in `overlay.tsv`. The sealed Program object remains byte-identical, with SHA-256 `8ce4965407d42f504ebb4b685799b43f3573d8dd154b4d113c28c691c4d6c0a2`.

The adapter declarations `GraceZipVerdict.optimized_with_recent_at_input` and `GraceZipVerdict.optimized_with_recent_64k_at_input` give the existing source transport contract with exactly 70 optimizer rows still required. The sealed audit checks the new declarations and all prior statements and checks that the previous dependency-hash inventory is preserved.

Run on Linux cluster CPUs. The first argument is the successful prior sealed 9/80 work directory containing `joined/` and `extended.core.antt`. Put the new output directory on the same filesystem so the prior objects can be hardlinked. The bundled Core adapter and three new object files are staged privately.

    ANTT_CORE=/path/to/antt-core bash replay.sh /path/to/sealed-9of80 /scratch/sealed-10of80

The separate free-recent source bundle supplies the rule generators and stock replay for the conditional proof. These are exact MIR and original-source transport claims. The executable and thread-exclusion proofs retain their own obligations.
