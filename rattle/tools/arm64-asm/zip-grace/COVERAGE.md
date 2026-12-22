# Lean-zip on Grace proof coverage

The integrated replay uses the original lean-zip ELF with SHA-256
3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866.
The full process theorem remains open. [Tracking issue](https://github.com/Aphoh/rattle/issues/94)

| Obligation | Checked in this checkpoint | Remaining |
| --- | --- | --- |
| Original MIR projection | Four lookups for each of 657 selected names, plus main and all 54 statics through pruning and vacating. Safety, whole releases and the source contract follow for that program. | Discharge the remaining optimizer rows and connect the resulting behavior to linked execution. [Source replay](source-verdict/projection/compacted/) |
| Optimization | Seven of the 80 changed function rows selected from the original 635. Both kernels accept the exact original contract through the optimizer under the 73 remaining row premises. | Certify each pending row in the exact program, including its intermediate inlining. [Exact optimizer replay and rows](source-verdict/projection/optimized/) |
| Static layout and initialization | All 54 ordered MIR blocks. The 31 retained blocks include 29 matched native symbols and two logical placements. The proof checks all 11 BSS objects and all 18 bytes of file-backed initializers and preserves all 54 ranges through successful startup to the linked main entry. | Maintain the relation during application execution. Establish the reachable native uses for the logical placements. [Static inventory](static-placement/) [Main-entry replay](static-main/) |
| Runtime calls | Nine frozen symbol bindings. Entered unmap and remap are checked under their ABI and kernel premises. For map the proof checks nine words through the request and four for a successful return. | Bind the map refusal and cleanup paths and establish the runtime premises at reached calls. [Integrated replay](replay.log) |
| Changed native output | Both rebuilt variants replayed with the existing function proofs. Table::new changes its frame and scratch register. Bits::fill_last changes registers in two condition sequences that govern a linked copy call. | Replay the same caller and heap proof on x86, Grace, and changed Grace output. [Rebuild and replay](perturbed-rebuild/) |
| Single-threaded execution | The integrated proof excludes attempts within simulated prefixes. The independent decoder scan checks every aligned word in all three executable pages and binds the scan to native fetch. | Preserve text and prove that indirect targets and kernel resumes uphold the checked syscall-preparation rule. [Native scan](native-thread-scan/) [Thread proof inventory](NATIVE-ATTEMPTS.md) |
| Grace fixtures | Eighteen independent valid, corrupt and boundary cases ran on the frozen bytes. | Preserve the exact ELF through final proof replay. [Grace receipt](fixture/grace-fast-prefix-recheck.log) |
