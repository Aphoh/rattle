# Candidate control graph for the frozen launch

Both stock AnTT kernels check two related certificates against the frozen
instruction words and model fetch. The first checks all 49,152 aligned
words for native indirect jumps, calls and returns. There are six
possible x16 branch or call sites, and every decoded RET uses x30. Outside
the spawn stub, the saved link or immediate syscall resume address is in
text and outside the spawn range and is free of syscall instructions.

The second certificate starts at the exact loaded entry and checks a
candidate set with 38,206 aligned addresses. Every admitted direct edge,
ordinary fallthrough, saved BL return address, and syscall successor
stays inside this set. The set excludes the spawn range and all decoded
BR and BLR instructions. The included diagnostic script generates the
candidate intervals from the frozen ELF. Acceptance uses the AnTT
decoder to check the set and all covered instructions.

A third certificate relates every pure AArch64 instruction result to its
possible next PCs. When the current PC is in the set, the text cells are
intact and a RET has a valid target, the actual fetch and pure step
remain in the checked set.

The whole-run proof still requires preservation of loaded text, valid
RET destinations from the actual call stack, and kernel transitions that
respect the checked resume and signal behavior. The graph excludes BR
and BLR after the current instruction is shown to belong to the set.

Run on a cluster CPU with the pinned stock tools and exporter on PATH.
The first replay checks 3,025 items and seven named roots. The second
checks 3,189 items and eight named roots. The third checks 3,698 items
and four named roots. All named roots have no axioms.

    bash replay.sh /path/to/prepared/source /path/to/decompress
