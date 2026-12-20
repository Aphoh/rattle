# The distance-one helper call in the fast decoder

[GraceZipShortCaller.compose](src/Lib.antt) gives the same shared
`Reaches` goal as [Thread.compose](../caller/src/Thread.antt) for
distance one and runs 2 through 15. It uses the common
`GraceZipCaller.Thread.entered` and `Back` definitions. It pushes the
MIR continuation selected by the optimized caller, invokes the
[short repeat simulation](../unit/src/Bridge.antt), and proves the
shared return step restores the caller frame list.

As for the multi-copy arm, the starting CPU is at the linked BL target,
the starting MIR is at the guard, and the helper's initial entry
conditions must hold. The abstract shared return witness is preserved.
The native setup and resume are proved separately in the caller bundle.
Long distance-one runs still require a shared proof.

Add `caller`, `unit`, and `caller-unit` to the multi bundle. Run

```sh
ANTT_CACHE_DIR=$(mktemp -d) sh caller-unit/replay.sh
```

Use a stable cache to retain elaboration across edits. The staging
script checks both MIR quotations and applies the extra distance-one
postcondition to the scratch copy of the native helper.

A fresh replay passed both kernels across 1,005 modules and 63,459 items.
