# From the real entry to the initialized temporary

[Prefix.from_entry](src/Prefix.antt) strengthens the
[long distance-one simulation](../bulk-run/README.md). It takes the
same `Bridge.Entry`, an outer slot size at most 366 bytes, 8-byte
alignment, and a `LoopsReady` proof for every valid initial state.

The proof obtains the seed byte from the live output window, derives
its 8-bit bound from initial processor agreement and handles the
shared MIR pointer check and load. It chooses concrete locations
inside the private 768-byte frame and quantifies over all four fresh
block identifiers, including arbitrary skipped identifiers.

| MIR stack object | Address relative to entry SP |
| --- | --- |
| First outer slot | −768 |
| Second outer slot | −384 |
| Byte temporary | −386 |
| Repeated array, 16 bytes | −402 through −387 |

[Space](src/Space.antt) proves room for the array after the first
three allocations. [Store](src/Store.antt) proves that no 16-byte
destination of the seed loop can overlap it, and verifies the actual
local write of the 16-byte payload. The proof uses the original
window's ownership and the ABI's private stack range.

The remaining `LoopsReady` premise begins just after the array store.
It includes the local memory conditions for the two transfer loops
and the final scope releases, plus the final MIR
[effect](../bulk-run/src/Bridge.antt). Discharging that premise is
still required for an unconditional long-arm body proof.

## Replay

Add this directory to the [bulk-run bundle](../bulk-run/README.md)
and run `sh bulk-open/replay.sh` from the CPU proof directory. To
test rejection, change 366 to 367 throughout a disposable copy of
`src/Space.antt`. The array now overlaps the byte temporary and
`fourth` fails its disjointness proof.
