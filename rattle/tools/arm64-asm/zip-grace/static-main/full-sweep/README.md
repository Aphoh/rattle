# Full empty-cache sweep after the first map refusal

All 85 table words are zero at the actual first map request and at the
entry to cache scavenging after the first ENOMEM reply. The proof
preserves the 69 untouched words from the loaded ELF and reuses the
checked writes of zero for the 16 remaining words. It derives permissions
for the complete table from the loaded writable segment and the runtime
writes' permission preservation. The zero sentinel and queue words
below the table are checked from the file bytes. The same launch stack
geometry provides the 240 writable scratch bytes.

The launch theorem follows the first ENOMEM result, then supplies a
native trace back to 0x414a28 after the complete sweep when the reached
stack-guard bound holds. It retains the prior admitted launch, mapping
width, stack-room, sysinfo response width and map headroom premises. It
also retains the startup trap alternative. The lower stack guard failure
continues to have the separate checked trap proof. The cleanup and
retry after 0x414a28 still need their reached-state certificate.

Run on a cluster CPU. The first argument is the existing work directory
produced by the first-refusal proof. It contains source/, transport/ and
refusal-entry/. The second argument supplies the exact frozen ELF.

    bash replay.sh /path/to/first-refusal-work /path/to/decompress

Both stock kernels accepted 16,328 items and all eight named roots,
each without axioms. The source replay re-exports the checked closure
and compares every object and statement hash.
