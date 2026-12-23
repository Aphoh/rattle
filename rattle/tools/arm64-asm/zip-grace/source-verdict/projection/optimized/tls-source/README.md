# Exact TLS destructor optimizer certificate

The MIR slice now checks 9 of the 80 changed rows. This delta discharges `0x5109202a825b3ef6`, linked symbol `rt_f1`, captured name `os::thread_local::destroy_all`. It checks the exact output function against the original compacted program and the shared `picked` instance map. The output replaces 28 source statements with 19 statements, counting statements inside branches and loops.

The certificate applies three checked passes. The propagation pass follows local copies, proves that the 8-byte pointer field in the TLS cell has the required first-field layout, and rewrites its load and store to the two nested field projections. The control pass drops the redundant outer block, preserving the loop exit, null-return guard and indirect call. The copy pass erases eight dead slots and checks the twelve surviving locals against the exact optimized function. The matcher found only this row with the complete pattern among the previous 72 open rows. The generator derives the removable locals to a fixed point and validates the surviving local map with AnTT.

Both kernels checked 20,711 items from a clean proof source replay. All nine named audits reported no axioms, with the native `nat`, `char`, and `string` extensions enabled. Changing the composed load's nested field index from 0 to 1 caused a rejection in the propagation certificate.

The post-source transport theorem `ZipTlsDestructor.through_destructor_slice` takes 71 outstanding exact optimizer-row proofs and the existing source refinement premise. This bundle does not prove that native execution invokes, excludes or implements the destructor.

## Replay

Run on Linux cluster CPUs with a fresh output directory. The stock replay uses the packaged closure. The source replay takes the work directory from the previous **8/80 portable full-source replay**. It verifies the prior resize source hash, reuses that prepared tree, regenerates this certificate and compares its source byte for byte. Both modes compare every named statement and the canonical dependency inventory.

The source replay is included here. For stock-only replay, take closure.tgz
from the independent portable archive beside the scripts. The archive is
available on the cluster under
/scratch/grace-tls-exact.W3kAeORd/tls-destructor-9of80-portable.tgz with
SHA-256 a287cc23eba9e6c711f2af0f2d092a5f4d9aea7b5768ad468c5ae851d560a467.

    ANTT_CORE=/path/to/antt-core bash replay.sh stock /scratch/fresh-tls-stock
    ANTT=/path/to/antt ANTT_CORE=/path/to/antt-core EXPORT_CLOSURE=/path/to/export-closure       bash replay.sh source /scratch/fresh-tls-source /scratch/previous-8-of-80-source

Tool identities appear in `tools.sha256`. There were no changes to the prior packages, checkout, shared source, or Grace ELF.
