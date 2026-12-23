# Reached decoder heap resources at the dynamic first miss

The repeatedly used decoder step already exists. `NativeColdCacheSteps.install_dynamic`
is the outstanding transition callback in `NativeDecoderBlockStep` for a
reached dynamic header with an empty dynamic slot.
`FirstColdCacheStep.first_dynamic_cache_miss_is_native_stream_step` implements
the first miss when both caches are empty, using reached
`WarmTableAllocationAt`, the paired table construction's declarations and
locals, and a parsed header. The warm-hit and repeated stream rules remain
as published.

This delta supplies parts of the reached allocator witness:

- `warm_heap_survives_header_refill` reuses the checked memory effect in the
  actual `NativeHeaderReady` to transport TLS, arena words, and the queued
  page from before the refill to dispatch. It takes TP equality separately.
  `cold_output_dispatch_has_warm_heap` starts from the checked cold output
  when the path to the pre-refill header establishes the same heap effect.
- `medium_allocation_from_header_heap` constructs the complete
  `MediumTableAllocationAt` from the warm heap, reserve, and explicit
  interval placement. Its `MediumCacheBuffers` guards protect the input and
  output against arena, descriptor, and table writes. It covers the second
  and third payload selectors and allows output and the future table to
  occupy different intervals in the same mapped segment.
- The optional `wide_header_from_placed_heap` case calls the actual
  `next_wide_header_from_entry_with_thread_pointer` machine proof. It
  obtains the full allocation package using the interval constructor
  before the header, then uses its returned TP equality and
  `FrozenHeaderResources.header_retains_medium_allocation` to retain that
  package into the actual parsed header. It needs no extra TP witness.
- `first_dynamic_miss_from_placed_header_heap` source-checks the call to
  the existing shared first-miss step with the derived warm allocation.

The evidence still needed for the global frontier-to-verdict claim is the
actual caller/heap state and interval placement for each initially empty
dynamic dispatch, plus the shared initial/re-entry simulation linking
those native states to the original program verdict. The existing
launch-built warm allocation at a first fixed header uses the fixed
15-byte payload fixture. The generalized interval proof does not assume that
payload length. For the stated output-before-table class it assumes
positive output capacity, which prevents the output start equaling the
table base at the zero-length boundary even though the required
`Apart` would still rule that equality out.

## Replay

```sh
./replay-source.sh /path/to/maps/source/rattle/tools/arm64-asm/proofs/zip-checksum-block-check /new/base-output
./replay-source.sh /path/to/frozen-header/source/rattle/tools/arm64-asm/proofs/zip-checksum-block-check /new/wide-output /path/to/frozen-header/driver
tar -xzf grace-decoder-allocator-entry-objects.tgz
./replay-objects.sh objects wide-objects
```

Source replay requires the prepared dependency mounts. The stock replay
checks the standalone allocator projections and the composed wide header
proof directly from the archived objects. The source-only final wrapper
uses the existing published shared first-miss root without changing it.

The standalone replay checked five roots, 2,863 items in 165 modules. The
wide overlay replay checked four roots, 11,158 items in 526 modules. Each
passed both stock kernels and reported no axioms for the named roots.
