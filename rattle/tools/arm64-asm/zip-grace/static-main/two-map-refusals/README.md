# Two refused map requests from frozen launch through SIGTRAP

The first ENOMEM path reaches the cache sweep and retry. The proof checks
that the cleanup writes stay separate from the reservation words, constant
runtime words, and the caller's saved frame. It derives the full second
request's frame and runtime words from the earlier reached state. The
callback link is a parameter of the counted instruction proof. Its first
map instantiation equals the original symbolic return. Its second map
instantiation supplies a null result at the actual retry continuation.

If Linux replies with ENOMEM to both requests, the admitted launch reaches
one of the two exact SIGTRAP addresses 0x414dac and 0x414db0 after the second
null return, or the previously checked startup trap. This proof retains
the existing launch and host premises and the recorded 240-byte headroom.
It follows this modeled resource outcome. It leaves other map responses
and the relation of this trace to the original MIR for subsequent proofs.

Run with the pinned tools on Linux cluster CPUs. Start with the work
directory from the parent map-retry proof. It contains the prepared source,
the full-sweep proof and the retry project. Use the same frozen ELF.

    bash replay.sh /path/to/map-retry-work /path/to/decompress

Both kernels accepted 16593 items and ten named roots without axioms.
The object manifest and statement hashes are checked by the source replay.
