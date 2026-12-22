# Fresh perturbed rebuild checks

The unmodified lean-zip sources regenerated all 23 recorded RTBs on
Linux amd64. The baseline ELF matched the frozen Grace executable
byte for byte. The test emitter changes generated two different ELFs.
Each passed a clean-cache replay of the existing proofs in both stock
AnTT kernels without axioms.

| Check | Variant ELF SHA-256 | Replay scope |
| --- | --- | --- |
| Table::new | 8d42c1048e677ea73125c1f9fb651c09987483695353dc6584c6fb9ddec1b169 | 78,013 items and 3 named results |
| Bits::fill_last | ea226b358bb92b8025d5a6a2781e7b566606c634f97e8facd2a1ed3aa3646d74 | 78,065 items and 6 named results |

Table::new uses 16 more bytes of stack and x16 for its prologue
temporary. The body checks return, defined result bytes, saved
registers and the memory footprint under its caller premises.
Bits::fill_last uses x10 for two condition sequences. Its proof
checks both outcomes of the linked copy call and all 24 result bytes.
The checker uses the existing internal stack slots and linked
entry addresses. A perturbed allocator proof and replay after moving
internal slots or helper entry addresses remain open.

The build used PR 27 commit b3806850475bd52761ae1f4e90bbd15cf5a31f4a,
the pinned x86-64 compiler with SHA-256
f33002fbf311d44a0c1d4df229dbcbed5bdb06e401a992fb12f615fdc35747e0,
and GNU AArch64 binutils 2.40. To regenerate the executables, use the
checked codeload archive, the 23 serialized inputs from
tools/arm64-asm/tests/zlib.sh lean-zip at that commit, and the scripts
in rebuild-codeload. The expected first output hashes are recorded in
builds-filtered.log.

```sh
bash rebuild-codeload/reproduce.sh "$PR27_ARCHIVE" "$RTBS" "$TABLE_OUT"
bash rebuild-codeload/reproduce.sh --fill-last "$PR27_ARCHIVE" "$RTBS" "$BITS_OUT"
bash replay.sh "$PR30_ARCHIVE" "$TABLE_OUT/baseline.elf" "$TABLE_OUT/variant.elf" "$BITS_OUT/variant.elf"
```

Run on a Linux amd64 cluster CPU using the pinned release tools on PATH.
The replay restores the exact checker snapshot and reconstructs the
historical Grace proof inputs from this directory's parent plus the
archived differences. It checks the source archive and all three ELF
hashes before preparation. The two stock kernel receipts and the exact
changed instruction words are in this directory.
