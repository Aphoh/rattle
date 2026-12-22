# Exact source verdict through static vacating

The stock AnTT kernels checked 106,133 items and 21 named roots without axioms.
The source is the same 27-layer program as the sealed Program.theorem and
Program.whole_releases. It uses x86_64 MIR and the captured Linux configuration.
The original entry ID is 0x99f2443abf5b7e5b.

## Checked claims

* GraceZipVerdict.with_items_agrees checks that replacing the original program's
  item dictionaries with the captured projection produces exactly that projection.
  It uses definitional equality for the other fields, including 54 ordered statics.
* GraceZipVerdict.compacted_at_input applies the checked pruning and vacating
  theorems to the original verdict for any mapping budget, runtime defaults,
  and Linux input satisfying are_possible. The projected program keeps 31
  static declarations and replaces 23 hidden ones with an 8,192-byte zero
  array and 22 zero-length arrays in their original positions.
* GraceZipVerdict.compacted_64k_at_input specializes the same theorem with
  grace_mapping. The statement fixes page_bytes to 65,536 and quantifies over
  max_request. Choosing the host limit remains a separate host-model obligation.

The compacted source is safe. For each reachable awake thread requesting an
unmap or remap, the request names a complete allocation. Every compacted
ShowingAt snapshot, including its resource ledger, transfers to the original
source. AllowsAt transfers the entire behavior using a fair execution with a
monotone cofinal clock. This implication retains the may-hang parameter.
Termination also uses the original contract’s returned-call and finite-call assumptions.

The proof ends at the compacted pre-optimization source. Remaining steps
include physical placement of the static blocks, optimization and native
execution correspondence, and thread exclusion.

## Replay

Use the previous verdict projection's replay directory. It must contain
combined/ and finite.core.antt. The previous projection's --prepare-only
mode can reconstruct them from the original verdict objects-closure.
Set TMPDIR to a writable scratch directory and use format-98 stock antt-core
on PATH or set ANTT_CORE to its absolute path. Run on a cluster CPU.

    bash replay.sh /path/to/projection-replay-directory

The replay checks file digests, adds 63 modules and expands 20 module slices,
and checks the 4,401 resulting modules and the extended core file together.
Use --prepare-only before the path to verify the input reconstruction alone.
The stock replay enables the nat, char and string native extensions and a
500 million step limit per task.

The core SHA-256 is
0a8e29d0a4f48b0ed97621fe8a47638f09015177f9091aa12aa2c775b233352e.
The stock checker and raw replay digests are recorded in replay.log.

