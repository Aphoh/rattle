# Carrying decoder allocation across header refill

The wide native header proof now exports its existing TPIDR_EL0
preservation. The old wide-header theorem still returns the same
specified state and trace. The allocation transport checks the byte
effects below the builder stack reserve. It carries the arena words,
TLS pointer, queue, mapping rights and buffer separation to the
actual header state. The same proof handles either medium page layout
and does not assume a fixed or dynamic header tag.

For a parsed first dynamic header with both caches empty, the new
composition uses this transported allocator state to enter the
existing dynamic-table construction and decoder stream step. The
claim retains the pre-header allocation and buffer evidence, the
parsed-header witness, the original header bounds and the existing
MIR tables caller witnesses. The short refill still needs an explicit
TPIDR_EL0 projection, and the full native launch-to-decoder and loop
proof still needs reached evidence for each iteration.

Run on cluster CPUs with the pinned tools on PATH. The first argument
is the prepared canonical Grace source root with the existing linked
decoder proofs. The second is the original frozen ELF.

    bash replay.sh /path/to/canonical-grace-source /path/to/decompress

Both stock kernels accepted 26040 items and seven named roots without
axioms. Replay checks all exported objects and the statement hashes.
