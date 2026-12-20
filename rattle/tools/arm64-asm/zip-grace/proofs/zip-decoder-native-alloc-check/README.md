# First native decoder allocation

The checked path starts with the first allocation call emitted for a decoder input of 524,288 bytes. The checked sizing formula yields 2,162,688 bytes with alignment 1. The call enters `rt_f11` at `0x416474` with return address `0x4189a4`.

The medium-size branch asks `rt_f2` for a cache entry in slots 48–63. Each slot is assumed writable and initially zero. The proof executes both swaps for all 16 slots and restores the cache-miss result. The populated old-input slot 16 lies outside this bin. The following null `rt_f3` call uses the two zero controls.

The trace then executes the fresh heap-map branch with a null TLS handler and zero heap gate. The syscall at `0x410b50` requests `0x281000` bytes, and the Grace Linux model rounds its mapping to `0x290000`. For any admitted nonzero mapping base, the execution returns to the decoder at `0x4189a4` with x0 equal to zero, x1 equal to base plus 64, and the original SP. The first header word is the base, the second is the raw end, and the payload remains zero throughout the rounded mapping.

Different input lengths can choose different sizes and cache windows. A cache hit can bypass the fresh mapping. Zero-sized and small allocations have separate paths, and sizes above 4 MiB skip this medium-cache path. Live TLS handlers or a nonzero heap gate can also change the path. The modeled mmap refusal is checked at the syscall boundary. This proof covers the successful continuation.
