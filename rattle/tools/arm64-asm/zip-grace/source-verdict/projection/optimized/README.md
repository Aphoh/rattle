# Table::new and transport through the optimizer

This extends the exact source verdict and the six-row optimizer experiment.
The starting ELF identity stays fixed at
3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866.
The check is at the MIR level. No ELF bytes or application sources change.

## What the proof establishes

* TableInlining.table_row checks a concrete Derived proof from
  ZipGraceOptimizer.Mir6.item581 to ZipGraceCompleteMir.Mir5.item64 at
  0x24ef6f9b11240ea6, corresponding to rt_f28. Its context is the exact
  compacted source, and the instance map is OptimizerSlice.picked.
* The generator finds three nullary calls to two distinct functions in
  the captured input. The first is 0x0d1871ed5d8e1887 (Mir5.item550).
  The second is 0xfaf114345dd75965 (Mir6.item578), used twice. Neither
  is a selected output row. They are offered as original shared functions
  via as_shared, with lookups checked in the compacted source.
* The first after_copying checks inline_body, last_return, environment,
  layouts and every local placement. The intermediate has 39 locals and
  16 statements. A second after_copying checks three join_assignment
  steps and injective local renaming to the exact 13 output statements.
  This is an admissible derivation through the compiler's relations.
  The optimizer's actual internal pass schedule is outside this claim.
* TableInlining.slice_derived maps OpenRows to AreDerived compacted
  (subset changes). There are 73 open top-level IDs in missing.tsv.
  The prior 80 changed IDs now have seven checked proofs. The remaining
  70 replacements and three fresh instances include 72 linked IDs and
  Global::reallocate. Intermediate inlining can require additional
  derivations, even for bodies outside the selected output rows.
* TableInlining.through_derived takes that abstract AreDerived proof and
  the existing SourceRefinement. It applies optimizing_composes_at,
  optimizing_keeps_whole_at, optimizing_keeps_showing_at, pruning_composes_at,
  pruning_preserves_whole_releases and pruning_keeps_showing_at.
  TableInlining.through_slice supplies the abstract proof via slice_derived.
* GraceZipVerdict.optimized_at_input and optimized_64k_at_input instantiate
  this composition with the actual sealed source theorem and release proof,
  including pruning and static vacating. Their remaining proof premise is
  OpenRows. For a permitted input (are_possible), a runtime configuration
  and a mapping budget, they establish source safety and whole releases at
  the exact post functions with compacted statics. They transfer ShowingAt
  and AllowsAt back to GraceZipVerdict.actual_program. The 64 KiB theorem
  uses 65,536 page bytes and an explicit maximum request.
* This result covers main. Native entry, ABI and optimized function
  correspondence, static placement, loader and runtime closure, thread
  exclusion and any stronger termination claim remain separate.

## Replaying on cluster CPUs

The stock replay needs the earlier exact source-transport replay directory
containing joined/ and transport.core.antt. That checkout can also be
reconstructed with its --prepare-only command. Set ANTT_CORE to an absolute
stock antt-core path or put antt-core on PATH. Use a new scratch directory.

    bash replay.sh /path/to/source-transport-replay /scratch/opt-verdict

The --prepare-only option can precede both arguments to verify reconstruction
without a kernel run. The script checks SHA-256 manifests, restores the object
set and appends optimized.inc to the prior core statements. The stock command
uses both kernels, a 500 million step limit and native extensions nat, char
and string. It checks 117,457 items including the explicit core statements.
All 54 named roots must be axiom-free with matching statement and dependency
hashes. The manifests identify the statement inventory and the sorted unique
dependency hash lines. Parallel output order can change a raw log digest.

For independent source regeneration, use the recovered source tree with
the optimized prefix and whole-release adapters and the prior slice bundle.
For a fresh prepared Grace tree, apply shared-optimizer-transport.patch
at its root. The three upstream inputs are pinned in shared-optimizer-inputs.sha256.
Use the sibling optimizer-slice directory at the root of the Grace replay bundle
as the second argument to source.sh.

Set ANTT, EXPORT_CLOSURE and ANTT_CORE to absolute paths or use PATH.

    bash source.sh /path/to/source /path/to/slice/bundle /scratch/opt-table

This regenerates the two earlier modules, generates TableInlining, checks the
result byte-for-byte against Lib.antt, and replays the 31 optimizer-only roots
in both stock kernels. It finally mutates one intermediate 16-bit sentinel
from 511 to 510 in a private copy and requires rejection. The generator uses
an existing expression issuer. It is deliberately restricted to straight-line
nullary helpers with a final returned local. All generated witnesses are
checked, including the proposed intermediate body.

## Binding receipts

The original source replay has 4,401 modules. The exact joined export uses
4,583 modules. The delta adds 182 modules, expands 25 and replaces 68 exports
with the same item counts. The Program module and all 91 Quoted-* modules
stay byte-identical. All 27 quoted code layers, earlier statement hashes and
rendered dependency hashes are compared by binding.py. The new export takes
the original verdict objects and verified input modules together. Among the
422 optimizer and source-transport modules, 141 overlapped the original
objects, each with an identical encoded item body. The attached projection
manifest records every selection. No unchecked admission or axiom flag is
used in stock replay.


## Independent generalization

The optional generic check uses the successful source.sh directory.

    bash generic.sh /scratch/opt-table

GenericInlining.derives proves the constructor for every list of static
blocks and every instance map, with the same declarations and original
function table. GenericInlining.initial_table instantiates it as a Checked
row for the full optimizer source. GenericInlining.compacted_table produces
the same Row statement as TableInlining.table_row. This independent
8,467-item replay has three roots. It leaves the earlier whole-table 110/635
composition untouched. Other transformations that fold constants from statics
still need their own static evidence.
