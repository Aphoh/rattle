# Complete optimized MIR for the frozen ZIP ELF

This capture covers 635 and 157 function entries in the two optimizer
units sent to the emitter. The 792 entries include functions outside
the 83 linked ranges in the native executable. The shared AnTT checker
proves absence of the MIR spawn construct in the complete quoted table.
Its process theorem requires the starting state to satisfy
`FollowsSourceAt` for this table. The native ELF remains subject to
that refinement obligation.

On a Linux x86-64 worker, put the pinned release `rattle` and `antt`
on PATH and run `bash reproduce.sh PR27_SOURCE_ARCHIVE`. The script
checks the source archive, tools, and all 21 serialized input artifacts.
It builds a test-only producer and compares the complete optimized MIR,
quotation, ID ledger, and assembly with the pinned copies. The test
instrumentation serializes and reads the optimizer units before sending
those same decoded units to the existing quotation and assembly emitter.
The producer and format conversion are part of the provenance boundary.
[Producer replay](producer.log)

The enclosing ZIP replay uses `prepare.py` with the pinned compiler's
stock quotation script, checks the listing and ledger counts and order,
then checks the generated definitions in both kernels.
[Focused AnTT replay](dual.log)

The negative test replaces `M.addr` with `M.spawn` in the quote for
`global::extern-allocate`, ID `0x0a7575dce5020cf0`. This function is
outside the 83 emitted item IDs. The checked complete-table declaration
and its two dependent theorems are rejected. [Negative test](mutation.log)
