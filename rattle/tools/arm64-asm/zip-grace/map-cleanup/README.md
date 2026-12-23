# Cached-region cleanup in the shared runtime contract

The shared slot and direct map contracts now accept a host page width.
The 4096-byte instances preserve the existing x86 contracts. A live
cached region must satisfy the existing source region law and the host
alignment needed for the actual Linux service. The Grace specialization
rejects an address at 0x11000 even though it is aligned to 4 KiB.

The ARM64 runtime proof uses the common slot contract. It checks the
atomic swap at both frozen sites at 0x410bc4 and 0x410bdc. Given the
corresponding x14 value and ownership of that slot, the swap returns its
prior word in x0 and writes zero to the slot. After a nonempty slot is
selected, the same host-alignment proof supports dispatch through either
actual cleanup SVC at 0x410bd4 or 0x410bec once x0, x1 and x8 contain the
expected values. All the service requests refer to the fixed ELF.

The proof does not yet compose the entered refusal with both swaps, both
ignored results, and the common null return for every reached state. The
shared reached-slot proof and Grace startup premises have separate
replays in reached-slots and static-main/refusal. The direct runtime
contract is available independently of the remaining width-aware advice
path.

Replay with a prepared Grace source tree and the pinned stock AnTT tools
and closure exporter on PATH. Use a cluster CPU with scratch space for a
private source copy.

    bash replay.sh /path/to/prepared/source

Both stock kernels accept 29,381 items and all 13 named results without
axioms. The audited results include the existing x86 executable theorem,
the legacy ARM64 runtime theorem, and the frozen cleanup sites. The exact
input source hashes and object receipt are included.
