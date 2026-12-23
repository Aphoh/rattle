# First cache slot after the first map refusal

The admitted frozen launch reaches the first ENOMEM map reply, returns null
and calls cache scavenging. The exact first cache word at 0x47c7f0 is
initially zero and preserved through launch, initial allocation, null keep
and the first map request. The same launch stack gap and placement prove
that 144 scratch bytes are writable. AnTT then checks that the actual
scavenge instructions reach the next iteration with index 1 and the first
word still zero, or the actual stack-guard trap. The launch startup trap
remains an allowed alternative.

This reuses the existing refusal and scavenge contracts. The launch, host
stack-room, page-width, sysinfo reply width and map headroom premises carry
through. The statement follows the first modeled ENOMEM result. It
establishes the first slot and leaves the rest of the sweep, cleanup and
second map request for separate proofs.

Use the work directory produced by the parent first-refusal replay, which
contains source/, refusal-entry/ and transport/. Run on a cluster CPU with
the pinned tools on PATH.

    bash replay.sh /path/to/first-refusal-work /path/to/decompress

Both kernels accepted 16,193 items and four named roots, each without axioms.
See stock.log for the statement hashes.
