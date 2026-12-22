# Lean-zip on Grace proof coverage

The integrated replay uses the original lean-zip ELF with SHA-256
3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866.
The full process theorem remains open. [Tracking issue](https://github.com/Aphoh/rattle/issues/94)

| Obligation | Checked in this checkpoint | Remaining |
| --- | --- | --- |
| Original MIR projection | Four lookups for each of 657 selected names, plus main and all 54 statics through pruning and vacating. Safety, whole releases and the source contract follow for that program. | Connect source behavior to the optimized and linked executable. [Source replay](source-verdict/projection/compacted/) |
| Optimization | The portable slice checks 6 of the 80 changed function rows selected from the original 635. The selected set includes linked functions and required extra MIR definitions. | The row list gives all 74 pending obligations in this snapshot. [Optimizer slice](optimizer-slice/) |
| Static layout and initialization | All 54 ordered MIR blocks. The 31 retained blocks include 29 matched native symbols and two logical placements. The proof checks all 11 BSS objects and all 18 bytes of file-backed initializers for retained blocks. | Carry the memory relation through startup and later writes. Establish the reachable native uses associated with the logical placements. [Static inventory](static-placement/) |
| Runtime calls | Nine frozen symbol bindings. Entered unmap and remap are checked under their ABI and kernel premises. For map the proof checks nine words through the request and four for a successful return. | Bind the map refusal and cleanup paths and establish the runtime premises at reached calls. [Integrated replay](replay.log) |
| Changed native output | Both rebuilt variants replayed with the existing function proofs. Table::new changes its frame and scratch register. Bits::fill_last changes registers in two condition sequences that govern a linked copy call. | Replay the same caller and heap proof on x86, Grace, and changed Grace output. [Rebuild and replay](perturbed-rebuild/) |
| Single-threaded execution | The integrated replay rules out thread-creation attempts within prefixes covered by the conditional simulation. | Establish whole-program reachability and exclude attempts from all reachable paths, including indirect transfers and kernel resumes. [Thread proof inventory](NATIVE-ATTEMPTS.md) |
| Grace fixtures | Eighteen independent valid, corrupt and boundary cases ran on the frozen bytes. | Preserve the exact ELF through final proof replay. [Grace receipt](fixture/grace-fast-prefix-recheck.log) |
