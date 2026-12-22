# Replaying the Grace optimizer selection

This checks a conditional MIR refinement against the recovered Grace proofs.
The underlying capture uses x86_64 MIR conventions and the frozen AArch64 ELF
with SHA-256 3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866.
No executable is rebuilt. No runtime or native claims follow from this bundle.

## Entry points and receipts

| Branch | Checked changed rows | Open changed rows | Stock items | Named roots | Entry point |
| --- | ---: | ---: | ---: | ---: | --- |
| base | 2/80 | 78 | 20,449 | 12 | OptimizerSlice.after_slice |
| extension | 6/80 | 74 | 20,477 | 19 | SliceExtensions.after_extensions |

Each branch has a roots.txt, a receipt.txt with statement hashes, Lib.antt
and a missing.tsv. The extension includes the base. Its four generated proofs
are listed in extension/issued.tsv. The original full-table 110/635 checkpoint
has its own source and denominator. Only two of those rows occur here. These
four new rows were proved in the compacted context. The global ledger stays
unchanged. The checker verified all named roots axiom-free with both kernels.
Native extensions were nat, char and string. Raw log hashes can vary with
parallel ordering. Replay compares every root statement hash and the digest
of sorted unique dependency hash lines printed by the stock checker.

## Exact claim

* The source is ZipGraceOptimizer.SourceTransport.compacted. The result is
  with_functions compacted ZipGraceOptimizer.Result.optimized.functions.
  The compacted static context stays fixed. It comes from 54 verdict statics,
  with 31 retained and the 23 hidden ones vacated. The producer's 1,840
  static declarations are not substituted for these. The existing verdict
  bridge separately supplies source safety for permitted inputs.
* The selection procedure starts with the 83 IDs of input/functions.tsv,
  including rt_f1 (the separate TLS destructor), and retained statics.
  Its scan of quoted integers only proposes names. The kernel checks
  is_closed on the result for main and the destructor separately, agreement
  of four lookup fields at each of 144 names, IsPruned from the program
  with 80 changes to the exact result items for both roots, and with_items
  equality. The names comprise 88 functions, 50 types, three impls and
  three TLS items. The five additional functions are four Global allocator
  methods and Option::drops_nothing. Eight of the 88 functions are unchanged.
  Among the 83 linked IDs, seven are retained and 76 change. The script
  compares the input inventory. The proof is at MIR level and does not
  certify the linkage of the ELF symbols or reachability from native startup.
* OptimizerSlice.complete_slice takes StillNeeded. For each pending ID this
  requires an exact result lookup and Derived against the compacted source,
  using one coherent picked instance map from the captured descriptors.
  Three fresh IDs and their candidates are in base/fresh.tsv. There are 75
  replacement obligations in base and 71 in extension. The base reuses
  the two scatter renumberings via certify_again. The extension discharges
  the four additional rows and maps its smaller Missing family to StillNeeded.
  Seventy-three of the 74 open rows have a linked symbol. The additional
  open row is Global::reallocate.
* OptimizerSlice.full_post_if_derived applies optimizing_composes_at
  to AreDerived compacted (subset changes), then pruning_composes_at.
  Both entry points take a mapping budget, runtime configuration, outstanding
  row evidence and IsSafe for main at the compacted source. They conclude
  IsSafe for main at the result and transfer AllowsAt back to the compacted
  source for every hanging-call policy and behavior. No ShowingAt or whole
  release transfer through optimization is claimed. The second pruning
  proof provides a structural result for the destructor. Separate execution
  or exclusion of its native adapter remains open.

## Reproduce on cluster CPUs

Use the prepared source tree from the parent Grace replay. It contains the
two quoted MIR projects and SourceTransport.antt. The manifest receipts/inputs.sha256 pins their source
files. The source modes need stock antt, stock antt-core and the same
export-closure tool used for the recovered project. Set ANTT, ANTT_CORE and
EXPORT_CLOSURE to absolute paths or put those commands on PATH. Use a fresh
scratch directory name for every replay. The work directories must be absent.

    bash replay.sh base /scratch/opt-base /path/to/recovered/source
    bash replay.sh extension /scratch/opt-ext /path/to/recovered/source
    bash negative.sh /scratch/opt-ext

The extension source replay regenerates both modules in separate projects,
compares them to the bundled source, runs the development checker with a
new cache, exports the complete selected proof closure, and runs stock
antt-core --kernel both. The negative control makes a private copy, switches
the post body of Global::allocate to Global::allocate_zeroed with a different
call target, and requires rejection in row_177. The input projects stay intact.

The source commands above are self-contained given the prepared tree and tools.
The optional stock-only archive is available on the cluster at
/scratch/zip-optimizer-slice.EtzRVcrS/bundle/extended-objects.tar.gz. The stock mode
expects it beside replay.sh and checks it and its contents against the receipts.

    bash replay.sh stock /scratch/opt-stock

## Extending coverage

generator/next.py scans all pending replacements without function-name cases.
It uses the existing issuer parser and AnTT rules. One rule truncates an
unreachable tail after abort via Control.takes_first, ends and by_rearranging,
then drops unused locals through after_copying. A second drops pure assignments
to dead locals and matches the surviving call, return and renaming. Both
produce Row terms. An unsupported shape stays in missing.tsv. A bad candidate
stops kernel replay. Extend the rules and update the expected counts and
receipts in a fresh branch. Unknown or missing evidence always remains explicit.

The 80 top-level changes are sufficient if their proofs exist. Omitted rows
can still be required as intermediate bodies or instance witnesses during
inlining. For after_copying the closed and shared offers must themselves be
justified. If picked omits needed fresh instances, enlarge the selection and
recheck closure or independently derive the transformation. For from_constant
check each actual IsListed or IsConstant against the compacted statics.

The recorded Rewrite object omits IsRewrite.within proof terms. Applying
Joining.passes to the producer's full declarations also needs Suits.has_statics
for every declared static. A full-execution route would require a checked run
of rewrite and apply on compatible inputs plus proof of equality to the
frozen selected outputs. A direct certificate route can emit successive drafts
and their offered bodies, local renamings, environments and per-pass evidence
from Worker::optimize, improve, expand and the finisher, checking each step
through Derived, Pass and CopiesAt. Check original and final lookups in the
actual context and repeat all seven original producer comparisons separately.
The subset replay does not run those comparisons or assert a new producer run.

