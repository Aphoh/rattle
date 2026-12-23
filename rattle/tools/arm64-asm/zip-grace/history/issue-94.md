Part of #91. Keep the existing checkpoints on `arm64-codegen`.

Prove the decompression contract for these fixed, unmodified lean-zip ELF bytes on NVIDIA Grace with 64 KiB Linux pages.

`SHA-256 3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866`

## Current status

**The full decompression proof is open.** The fixed ELF passed 18 independent fixture runs on NVIDIA Grace with 64 KiB pages. Both kernels check reentry for stored, fixed, and dynamic blocks under the recorded premises. Both fixed paths, the dynamic path, and the stored path run the following native header read with retained input, output, and decoder scratch. A single checked native trace now carries the live fixed table from a nonfinal dynamic block into the following cached fixed block. The fixed result refines the stream equation at that reached bit position. Warm dynamic entry now uses the same parsed-header resources. The stored, cached fixed, and warm dynamic transitions preserve either empty or live inactive cache slots, with the bounds and guarded stack needed after the next header. The integrated replay now proves bit progress and the remaining fuel bound for all successful native block types. Stored, cached fixed, warm dynamic, and reserved branches now supply native transitions of the shared stream induction. The header dispatch reaches all four native branch targets, including the reserved-block rejection.

The published recursive theorem now covers arbitrary block sequences from the parsed native header. It takes two native step proofs as premises for the fixed and dynamic cache misses, and carries the reached process trace and its no-clone-attempt condition across the decoder loop.

Both cache misses now run from the parsed header through the MIR-checked constructor to the same warm allocator entry. That trace requires the warm arena shape and the guarded reserve.

Both cache-miss traces now reach the same queue-unlink entry. Under the queued-page metadata premise there, the same allocator and native copy proof restores either caller and returns a live table.

The parsed-header trace now reaches either native constructor return with the exact MIR table encodings in the new allocation. It carries queued-page metadata from the parsed header through unlink and preserves the caller words, the unaffected heap, and the no-clone-attempt trace under the stated premises.

The dynamic path now installs its returned table and reaches the HCLEN reader. The fixed path installs the fixed table and reaches the shared symbols call with the codec table relation. Both retain a no-clone-attempt trace from the parsed header under the listed allocator premises.

The already allocated first dynamic table now runs through the same refill and codec theorem as the cached path. Its proof supplies the native block outcome and codec equation.

The first fixed block now reaches the checked decoder outcome, including the following header on a nonfinal success, under the stated allocation and buffer premises. The stream induction accepts an architecture-independent ready-state invariant and checks that each chosen step restores it before recursing.

One native fixed-block transition now serves both the first allocation and the cached path. The first allocation supplies the checked codec result and reached trace. The continuation premise concerns the actual following header on nonfinal success.

A fixed miss with the stated arena and placement premises and an empty dynamic cache now supplies the complete native block transition. The following parsed header carries the newly installed fixed table, the empty dynamic slot, the guarded stack, the linked constants and the required buffer bounds.

Either first cache miss now supplies a complete native block transition from the parsed header under one set of warm arena and allocation placement premises. Each trace installs its table, runs the decoder, and supplies the ready-state invariant at its own following header when that header parses.

The x86 Linux `mmap` proof and the linked AArch64 mapping bridge now use the same reservation, refusal, and grant lemmas in `RattleThreads.Mapping`. Both kernels audit the x86 `provides_mmap` theorem and the Grace mapping outcomes. Page size is a parameter of the shared model. The host proofs supply the syscall and placement facts.

The [coverage ledger](https://github.com/Aphoh/rattle/tree/0b8bdc119c1e572d2e36e2f8b45f093820ad06c9/rattle/tools/arm64-asm/zip-grace/COVERAGE.md) records obligations and replay commands. The sealed original-source proof takes 66 exact optimizer-row premises. The native read proof establishes buffer separation on the first allocation, short-read loop and first 256 MiB growth. The merged handler theorem uses the same 74-site saved-word premise as the one-actor and no-thread-attempt result. Under the recorded stack headroom, two modeled ENOMEM replies reach the actual SIGTRAP path. The linked read and write instructions share one checked selector and routine proof, and the x86 waiting read projects the same shared send-memory rule. The native-to-source match at every call remains open. Shared send and waiting-transfer proofs now derive read-buffer separation once a native waiting read is matched to its caller.

The whole ELF proof still needs the 66 optimizer rows and complete native simulation. Of 76 candidate restore sites, two are covered on every visit, 73 need saved-word evidence and the read stub needs a matching caller at every visit. The startup return at 0x410640 is covered on both checked probe traces. Other visits to that site remain conditional.

[Latest sealed optimizer checkpoint](https://github.com/Aphoh/rattle/commit/546e1caf6e109fe2e1a4e5b142b6b07aa1f052c6)

[Two-refusal and linked I/O checkpoint](https://github.com/Aphoh/rattle/commit/a988fc93ccbbdbea0aa67a722713e0f5bf92d0f4)

[Thirteen-row sealed optimizer checkpoint](https://github.com/Aphoh/rattle/commit/d7de96746d6b21c724d6f63e0177b84f6b73940c)

[Reached map retry and ARM dispatch checkpoint](https://github.com/Aphoh/rattle/commit/82e0e12bf630497ac4d2a39ac3eca33cf09f46bb)

[Twelve-row sealed optimizer checkpoint](https://github.com/Aphoh/rattle/commit/93b972247f35b7d462ed7693918a937a26ad4bcf)

[Complete first sweep and matched read checkpoint](https://github.com/Aphoh/rattle/commit/67a125aa4c4ee8332cdb21ec888f85b37ac8ffdf)

[First scavenge and shared handler checkpoint](https://github.com/Aphoh/rattle/commit/d53aee827ef2a8b7ce559820cda82c8e6ca8def4)

[Ten-row sealed optimizer, read and signal checkpoint](https://github.com/Aphoh/rattle/commit/9a3f48670e233fe1e2d2cdb85fe40d9b03f612cc)

[Nine-row optimizer and runtime restore checkpoint](https://github.com/Aphoh/rattle/commit/4275c14dba34fcb7538c98da1351803cc67d6558)

[Eight-row optimizer and native-prefix checkpoint](https://github.com/Aphoh/rattle/commit/b5abe43ce4765b6e7da457f514f4d9523d862ae9)

[Refusal and control checkpoint](https://github.com/Aphoh/rattle/commit/5429b4c61dcca569976527af55e7e7762e5848e3)

[Source, startup and text checkpoint](https://github.com/Aphoh/rattle/commit/e46c079d2c5f83fcea4bed5037fe64829c05e6a0)

[Previous integrated checkpoint](https://github.com/Aphoh/rattle/commit/221cb9b2a6bbc4a2a2592fd18430356e8a98a9d7)

| Published replay | Kernel items | Distinct results audited with no axioms |
| --- | ---: | ---: |
| Integrated proof, exact root dependency closure | 95,265 | 961 |
| Exact source verdict and MIR projection | 103,691 | 14 |
| Exact source verdict through pruning and vacating | 106,133 | 21 |
| Source verdict through optimizer, with 73 remaining row premises | 117,457 | 54 |
| Sealed source verdict through optimizer, with 72 remaining row premises | 117,507 | 60 |
| Sealed source verdict through optimizer, with 71 remaining row premises | 117,580 | 66 |
| Sealed source verdict through optimizer, with 70 remaining row premises | 117,669 | 72 |
| Sealed source verdict through optimizer, with 68 remaining row premises | 117,832 | 79 |
| Sealed source verdict through optimizer, with 67 remaining row premises | 117,947 | 85 |
| Sealed source verdict through optimizer, with 66 remaining row premises | 118,057 | 91 |
| Conditional native read restore and first-growth paths | 21,671 | 55 |
| Whole-prefix signal dispositions under reached restores | 15,268 | 7 |
| First map refusal into the first cache-slot scan | 16,193 | 4 |
| Handler dispositions and singleton thread under shared remaining restores | 15,448 | 8 |
| Complete empty-cache sweep after first ENOMEM under reached guard | 16,328 | 8 |
| First ENOMEM through cleanup to the exact second mmap request | 16,450 | 6 |
| ARM stdin and write dispatch with linked read request premise | 5,823 | 15 |
| Reached two map refusals through SIGTRAP under launch and headroom | 16,593 | 10 |
| Linked ARM stdin read and write wrappers with shared selector | 14,742 | 61 |
| Linked x86 waiting-read send with shared memory proof | 44,679 | 8 |
| Matched read callers, saved words and residual native attempts | 23,389 | 74 |
| Shared caller send memory across mapping widths | 8,440 | 15 |
| Restore at startup probe return under the reached continuation premise | 16,264 | 7 |
| Native output restore induction | 15,042 | 30 |
| One modeled actor and no attempted thread creation | 14,761 | 3 |
| Both restores on the reached first map refusal | 16,159 | 4 |
| SIGPIPE local window and direct ingress | 11,154 | 6 |
| Native thread-attempt exclusion with reached restore premise | 14,872 | 17 |
| Shared caller-frame law and native frame adapter | 11,673 | 5 |
| Linked startup signal handlers | 15,125 | 6 |
| Reached rt_sigaction site | 14,611 | 3 |
| Linked startup static preservation | 18,640 | 6 |
| Independent executable-page scan and loader fetch | 10,526 | 11 |
| First refused map from linked launch to null return | 16,119 | 6 |
| Shared runtime slot routines and frozen native sites | 29,381 | 13 |
| Reached slot and direct map plan | 8,461 | 13 |
| Native control graph and loaded entry | 3,189 | 8 |
| AArch64 pure-step closure under the return target premise | 3,698 | 4 |
| Short refill | 96,150 | 9 |
| Mixed Linux path | 112,594 | 106 |

The rows are separate replays. The checklist tracks the work needed for the whole-program theorem.

[Latest checkpoint](https://github.com/Aphoh/rattle/commit/70a91888ccdaf702c270effa1903a2da65ecbe06) · [Proof and premises](https://github.com/Aphoh/rattle/blob/70a91888ccdaf702c270effa1903a2da65ecbe06/rattle/tools/arm64-asm/ZIP-PROOF.md) · [Integrated replay](https://github.com/Aphoh/rattle/blob/70a91888ccdaf702c270effa1903a2da65ecbe06/rattle/tools/arm64-asm/zip-grace/replay.log) · [Short-refill replay](https://github.com/Aphoh/rattle/blob/70a91888ccdaf702c270effa1903a2da65ecbe06/rattle/tools/arm64-asm/zip-grace/fixture/dynamic-symbols-short-stage226-replay.log) · [Mixed Linux replay](https://github.com/Aphoh/rattle/blob/70a91888ccdaf702c270effa1903a2da65ecbe06/rattle/tools/arm64-asm/zip-grace/fixture/mixed-linux-root-replay.log) · [Grace fixture log](https://github.com/Aphoh/rattle/blob/70a91888ccdaf702c270effa1903a2da65ecbe06/rattle/tools/arm64-asm/zip-grace/fixture/grace-fast-prefix-recheck.log)

## Checklist

### Checked milestones

- [x] Check first ENOMEM followed by a valid retry mapping grant. The actual wrapper returns the raw mapping address to the allocator continuation at 0x414c78. The metadata writes and payload return to the MIR caller remain open. Both kernels checked 16,563 items and seven roots. [Grant replay](https://github.com/Aphoh/rattle/tree/0b8bdc119c1e572d2e36e2f8b45f093820ad06c9/rattle/tools/arm64-asm/zip-grace/static-main/retry-grant/)
- [x] Carry the allocator state across the actual wide refill and reuse the existing first dynamic cache-miss step. The theorem takes a pre-header allocation witness or checked interval placement plus the reached warm heap. Establishing this state at each decoder entry and covering short refill and reentry remain open. Both kernels checked 26,040 items and seven roots for the transport, plus a separate interval placement replay. [Header transport](https://github.com/Aphoh/rattle/tree/0b8bdc119c1e572d2e36e2f8b45f093820ad06c9/rattle/tools/arm64-asm/zip-grace/decoder-header-transport/) [Allocator placement](https://github.com/Aphoh/rattle/tree/0b8bdc119c1e572d2e36e2f8b45f093820ad06c9/rattle/tools/arm64-asm/zip-grace/decoder-allocator-entry/)
- [x] Build and pin one verified x86 Cat ELF. Both kernels checked its source verdict and separate linked-byte and loader claims. Hardware reached the exact held read, echoed the input, and exited 0. Direct composition with shared send-memory still needs the same-file linked source and reached caller relation. [Cat companion](https://github.com/Aphoh/rattle/tree/0b8bdc119c1e572d2e36e2f8b45f093820ad06c9/rattle/tools/arm64-asm/zip-grace/native-thread-scan/reached-prefix/x86-verified-cat/)

- [x] Certify the exact sweep-if-due optimizer row using the existing block-exit, inlining and value-propagation proof. A changed early-return depth is rejected. The sealed original source takes 66 remaining optimizer rows and preserves all 85 prior statements. [Source and generator](https://github.com/Aphoh/rattle/tree/546e1caf6e109fe2e1a4e5b142b6b07aa1f052c6/rattle/tools/arm64-asm/zip-grace/source-verdict/projection/optimized/sweep-if-due-source) [Sealed proof](https://github.com/Aphoh/rattle/tree/546e1caf6e109fe2e1a4e5b142b6b07aa1f052c6/rattle/tools/arm64-asm/zip-grace/source-verdict/projection/optimized/sweep-if-due-sealed)

- [x] Check two modeled map refusals through the actual SIGTRAP endpoint. The second null return specializes the same counted runtime proof to the retry continuation. [Two map refusals](https://github.com/Aphoh/rattle/tree/a988fc93ccbbdbea0aa67a722713e0f5bf92d0f4/rattle/tools/arm64-asm/zip-grace/static-main/two-map-refusals)
- [x] Verify both linked ARM I/O wrappers using one selector for the instruction and syscall number. Check the frozen bytes and reject MOVZ 64 at the read site, preserving the five prior public statement hashes. [Linked I/O](https://github.com/Aphoh/rattle/tree/a988fc93ccbbdbea0aa67a722713e0f5bf92d0f4/rattle/tools/arm64-asm/zip-grace/native-thread-scan/reached-prefix/linked-io)
- [x] Check the x86 waiting-read state against the same shared send-memory rule. The linked state witness and independently run x86 reader fixture remain distinct. [x86 replay](https://github.com/Aphoh/rattle/tree/a988fc93ccbbdbea0aa67a722713e0f5bf92d0f4/rattle/tools/arm64-asm/zip-grace/native-thread-scan/reached-prefix/x86-send)

- [x] Certify the exact kept-release optimizer row, with checked early-return inlining and pointer address propagation. An independent mutation test rejects changing its exit depth. The sealed original source now takes 67 remaining row premises and preserves all 79 prior statements. [Source and generator](https://github.com/Aphoh/rattle/tree/d7de96746d6b21c724d6f63e0177b84f6b73940c/rattle/tools/arm64-asm/zip-grace/source-verdict/projection/optimized/kept-release-source) [Sealed proof](https://github.com/Aphoh/rattle/tree/d7de96746d6b21c724d6f63e0177b84f6b73940c/rattle/tools/arm64-asm/zip-grace/source-verdict/projection/optimized/kept-release-sealed)

- [x] Check the exact scratch frame, saved request size and cleanup path to the second mmap under the reached stack headroom. The second reply is still open. [Map retry](https://github.com/Aphoh/rattle/tree/82e0e12bf630497ac4d2a39ac3eca33cf09f46bb/rattle/tools/arm64-asm/zip-grace/static-main/map-retry)
- [x] Use the Linux call table and operand narrowing to dispatch the shared write and stdin-read behaviors. The dispatcher retains the linked read request and return premise. [ARM dispatcher](https://github.com/Aphoh/rattle/tree/82e0e12bf630497ac4d2a39ac3eca33cf09f46bb/rattle/tools/arm64-asm/zip-grace/native-thread-scan/reached-prefix/read-dispatch)

- [x] Certify the exact shrink and reset optimizer rows. The reset certificate inlines a checked shrink offer. Both kernels replay the sealed original Program and preserve all 72 prior statements. The remaining row count is 68. [Source certificates](https://github.com/Aphoh/rattle/tree/93b972247f35b7d462ed7693918a937a26ad4bcf/rattle/tools/arm64-asm/zip-grace/source-verdict/projection/optimized/shrink-reset-source) [Sealed proof](https://github.com/Aphoh/rattle/tree/93b972247f35b7d462ed7693918a937a26ad4bcf/rattle/tools/arm64-asm/zip-grace/source-verdict/projection/optimized/shrink-reset-sealed)

- [x] Derive that all 85 cache slots are zero and writable after the first refused map. Check the full sweep and exact continuation 0x414a28 when the stack guard holds. [Sweep replay](https://github.com/Aphoh/rattle/tree/67a125aa4c4ee8332cdb21ec888f85b37ac8ffdf/rattle/tools/arm64-asm/zip-grace/static-main/full-sweep)
- [x] Prove the read saved-word restore from the matched incoming caller, waiting transfer and actual push. The shared send theorem retains the stack ownership witness across arbitrary mapping widths. [Read entry](https://github.com/Aphoh/rattle/tree/67a125aa4c4ee8332cdb21ec888f85b37ac8ffdf/rattle/tools/arm64-asm/zip-grace/native-thread-scan/reached-prefix/read-entry) [Shared send](https://github.com/Aphoh/rattle/tree/67a125aa4c4ee8332cdb21ec888f85b37ac8ffdf/rattle/tools/arm64-asm/zip-grace/native-thread-scan/reached-prefix/read-send)
- [x] Prove the saved continuation at 0x410640 after both checked startup probe outcomes. Maintain the residual premise for other reached visits. [Startup return](https://github.com/Aphoh/rattle/tree/67a125aa4c4ee8332cdb21ec888f85b37ac8ffdf/rattle/tools/arm64-asm/zip-grace/native-thread-scan/reached-prefix/startup-restore)

- [x] Derive the first cache-slot bytes and writable frame from the admitted launch, and run the actual first refusal through the first scavenge iteration or its guard trap. [Scavenge replay](https://github.com/Aphoh/rattle/tree/d53aee827ef2a8b7ce559820cda82c8e6ca8def4/rattle/tools/arm64-asm/zip-grace/static-main/first-scavenge)
- [x] Combine the handler and one-actor proofs under the same remaining saved-word premise. A cold replay reproduced all eight statement hashes and the complete object manifest. [Merged replay](https://github.com/Aphoh/rattle/tree/d53aee827ef2a8b7ce559820cda82c8e6ca8def4/rattle/tools/arm64-asm/zip-grace/native-thread-scan/reached-prefix/handlers-with-output)

- [x] Certify the exact free-recent optimizer row and replay the sealed original source with 70 remaining rows. The Program and all 66 prior statements match. [Sealed proof](https://github.com/Aphoh/rattle/tree/9a3f48670e233fe1e2d2cdb85fe40d9b03f612cc/rattle/tools/arm64-asm/zip-grace/source-verdict/projection/optimized/free-recent-sealed)
- [x] Derive input-buffer separation for the first map grant, short-read loop and first 256 MiB growth. Reuse caller-private stack ownership and the buffer contract to give the condition for any matched read. [Read replay](https://github.com/Aphoh/rattle/tree/9a3f48670e233fe1e2d2cdb85fe40d9b03f612cc/rattle/tools/arm64-asm/zip-grace/native-thread-scan/reached-prefix/read-restores)
- [x] Prove that each modeled prefix keeps every inherited signal disposition except for the possible change of SIGPIPE to ignored, under the reached restores premise. [Handler replay](https://github.com/Aphoh/rattle/tree/9a3f48670e233fe1e2d2cdb85fe40d9b03f612cc/rattle/tools/arm64-asm/zip-grace/native-thread-scan/reached-prefix/handlers)

- [x] Check the exact TLS destructor MIR and replay the sealed original source with 71 remaining optimizer-row premises. The source Program object and all 60 previous roots remain byte- or statement-identical. [Sealed replay](https://github.com/Aphoh/rattle/tree/4275c14dba34fcb7538c98da1351803cc67d6558/rattle/tools/arm64-asm/zip-grace/source-verdict/projection/optimized/tls-sealed)
- [x] Discharge the saved-word premises at the native write and report stubs for every reached visit. Under the remaining 74 candidate site premises, every modeled actor is thread index 0 with tid 1 and no prefix attempts Linux thread creation. [Write/report proof](https://github.com/Aphoh/rattle/tree/4275c14dba34fcb7538c98da1351803cc67d6558/rattle/tools/arm64-asm/zip-grace/native-thread-scan/reached-prefix/write-restores) [Actor proof](https://github.com/Aphoh/rattle/tree/4275c14dba34fcb7538c98da1351803cc67d6558/rattle/tools/arm64-asm/zip-grace/native-thread-scan/reached-prefix/write-restores/single-actor)
- [x] Derive both actual native restore states after the first map refusal from linked launch and certify their saved continuation words. Subsequent calls still need their own reached-state evidence. [Refusal restores](https://github.com/Aphoh/rattle/tree/4275c14dba34fcb7538c98da1351803cc67d6558/rattle/tools/arm64-asm/zip-grace/static-main/refusal-restores)
- [x] Check the exact SIGPIPE window for arbitrary callers. Classify its direct ingress, normal links and syscall resumes from the frozen bytes. [Local signal proof](https://github.com/Aphoh/rattle/tree/4275c14dba34fcb7538c98da1351803cc67d6558/rattle/tools/arm64-asm/zip-grace/static-main/startup-handlers/window)

- [x] Certify resize_or_abort against the exact optimized MIR and replay the sealed original verdict with 72 remaining row premises. All 54 earlier statements and their dependency inventory match. [Sealed replay](https://github.com/Aphoh/rattle/tree/b5abe43ce4765b6e7da457f514f4d9523d862ae9/rattle/tools/arm64-asm/zip-grace/source-verdict/projection/optimized/resize-sealed)
- [x] Check native absence of clone and clone3 at the low 32 bits of x8 for every modeled prefix with valid saved return words at its reached restores. The graph membership equality is machine-checked. [Prefix replay and premise](https://github.com/Aphoh/rattle/tree/b5abe43ce4765b6e7da457f514f4d9523d862ae9/rattle/tools/arm64-asm/zip-grace/native-thread-scan/reached-prefix)
- [x] Preserve suspended native return words via the shared caller-frame byte agreement and across the first actual mmap refusal. [Frame bridge](https://github.com/Aphoh/rattle/tree/b5abe43ce4765b6e7da457f514f4d9523d862ae9/rattle/tools/arm64-asm/zip-grace/static-main/frames)
- [x] Check startup handler dispositions at the linked main entry and localize reached syscall 134 to the SIGPIPE setup trap under the restore premise. [Startup handlers](https://github.com/Aphoh/rattle/tree/b5abe43ce4765b6e7da457f514f4d9523d862ae9/rattle/tools/arm64-asm/zip-grace/static-main/startup-handlers) [Unique site](https://github.com/Aphoh/rattle/tree/b5abe43ce4765b6e7da457f514f4d9523d862ae9/rattle/tools/arm64-asm/zip-grace/native-thread-scan/reached-prefix/sigaction)

- [x] Check the concrete refusal path from linked launch. Both kernels derive the startup runtime words at main and the first map trap, carry them through ENOMEM, and check the actual cleanup and null return. [First refusal](https://github.com/Aphoh/rattle/tree/5429b4c61dcca569976527af55e7e7762e5848e3/rattle/tools/arm64-asm/zip-grace/static-main/first-refusal)
- [x] Share the cached-region alignment and empty-slot continuations with the x86 proof. Bind the two ARM64 swaps and cleanup SVCs. [Native and shared runtime contract](https://github.com/Aphoh/rattle/tree/5429b4c61dcca569976527af55e7e7762e5848e3/rattle/tools/arm64-asm/zip-grace/map-cleanup) [Reached slots](https://github.com/Aphoh/rattle/tree/5429b4c61dcca569976527af55e7e7762e5848e3/rattle/tools/arm64-asm/zip-grace/reached-slots)
- [x] Check the exact loaded entry and all direct control edges of the candidate native graph. It excludes both register-indirect branch forms and the spawn stub. The checked pure-step theorem takes a reached return-target premise. [Control graph](https://github.com/Aphoh/rattle/tree/5429b4c61dcca569976527af55e7e7762e5848e3/rattle/tools/arm64-asm/zip-grace/native-thread-scan/control)

- [x] Specialize the original decompression verdict through the exact optimizer at 64 KiB. Seven of the 80 selected row changes are proved. The 73 remaining names are explicit in the premise and missing.tsv. [Proof and replay](https://github.com/Aphoh/rattle/tree/e46c079d2c5f83fcea4bed5037fe64829c05e6a0/rattle/tools/arm64-asm/zip-grace/source-verdict/projection/optimized)
- [x] Preserve the contents of all 54 compacted static ranges at the linked main entry. The proof covers the successful startup outcome under the launch validity and host stack premises. [Static startup proof](https://github.com/Aphoh/rattle/tree/e46c079d2c5f83fcea4bed5037fe64829c05e6a0/rattle/tools/arm64-asm/zip-grace/static-main)
- [x] Check decoded instructions at all 49,152 aligned locations in the loaded executable pages. Bind direct-target and syscall-preparation checks to native fetch. The full reachable trace remains open. [Native scan](https://github.com/Aphoh/rattle/tree/e46c079d2c5f83fcea4bed5037fe64829c05e6a0/rattle/tools/arm64-asm/zip-grace/native-thread-scan)

- [x] Replay the frozen map entry, actual mmap service request and successful ABI return. The 961-root integrated replay uses both stock kernels.
- [x] Verify initial placement and loaded bytes for all 54 MIR static ranges. The inventory records 29 exact ELF symbol matches, two logical placements and 23 vacated entries. [Static replay](https://github.com/Aphoh/rattle/tree/70a91888ccdaf702c270effa1903a2da65ecbe06/rattle/tools/arm64-asm/zip-grace/static-placement)
- [x] Rebuild two changed ARM64 executables and replay their existing function certificates. The same clean build regenerates the exact frozen ELF. [Perturbed builds](https://github.com/Aphoh/rattle/tree/70a91888ccdaf702c270effa1903a2da65ecbe06/rattle/tools/arm64-asm/zip-grace/perturbed-rebuild)
- [x] Publish the checked optimizer slice and explicit missing rows. The published slice discharges 6 of the 80 selected changes. [Optimizer replay](https://github.com/Aphoh/rattle/tree/70a91888ccdaf702c270effa1903a2da65ecbe06/rattle/tools/arm64-asm/zip-grace/optimizer-slice)

- [x] Transfer the original verdict through the actual pruning and static vacating. Both stock kernels check safety, whole releases, prefix observations and fair behavior for every permitted input and at 64 KiB. [Exact source transport replay](https://github.com/Aphoh/rattle/tree/1e01590a45eeee725899f80b52435c6d1f446a3f/rattle/tools/arm64-asm/zip-grace/source-verdict/projection/compacted)
- [x] Replay the shared Linux prefix and termination adapters and the x86 executable claim root with the page-aware pruning interfaces.

- [x] Check all 6 unmap words and 25 remap words at their linked symbols. Both use the shared caller and runtime refinement under explicit entry and host premises.
- [x] Check all 54 static visibility decisions. The 23 hidden entries fit into a checked 8 KiB range of writable zero cells. Placement for all retained statics is open.
- [x] Check single-thread conservation and exclude both Linux thread syscall numbers on simulated prefixes. The full simulation must still be proved from launch.

- [x] Check the exact source verdict against captured pre-optimizer MIR. The two stock kernels checked all 54 ordered statics and 2,628 table lookups across all 657 selected IDs. The replay proves pruning for the original linked source. [Source-to-MIR proof and replay](https://github.com/Aphoh/rattle/tree/809370f2232d86e6c7a3ad9a9aff5aa4e903a01b/rattle/tools/arm64-asm/zip-grace/source-verdict/projection)

- [x] Bind nine runtime entries to frozen ELF symbols and check the shared routine planner’s handling of operations proved unreachable in the actual MIR. The binary still contains the spawn stub. Whole-program exclusion of native thread-creation attempts needs proof from the loaded entry.

- [x] Share the linked entry preparation across host page sizes. Recheck the x86 whole-program theorem with the shared entry construction and derive host unmap alignment locally from reached MIR and the reservation chart.

- [x] Keep the reservation chart through reserve, grant and refusal. This makes every map reply available to the next reached allocator operation.
- [x] Replay Program.whole_releases and Program.theorem in both stock kernels, with no axioms. Compare all 21 MIR input payloads byte for byte. The checked transport from the source verdict to the pruned ARM program is still open. [Source verdict replay](https://github.com/Aphoh/rattle/tree/625daed99687110406a17343f1acf3b28492e1eb/rattle/tools/arm64-asm/zip-grace/source-verdict)

- [x] Prove shared initial process accounting and reservation ownership across widths. Preserve or retire the physical reservation chart through the actual retained and removed whole-unmap replies under the recorded reaching and mapping premises.

- [x] Replay the common request, grant and refusal accounting with the actual kernel step constructors. Keep the 4 KiB x86 dispatcher and check the 64 KiB Grace charge. The grant returns the renewed reservation chart.

- [x] Tie the entered Table::new certificate to the actual ELF symbol and the bytes loaded with 64 KiB pages. Prove the common function simulation under the recorded caller-entry and protected-image premises.

- [x] Prove both return and stack-overflow outcomes for a valid entered Table::new call under the recorded link and memory premises. Check the shared IsExit contract for the returned value, saved registers, stack and caller memory.

- [x] Replay the entire successful native Table::new instruction path alongside both original MIR reservations. Check preservation of the stack, saved registers and oracle through the constructor and runtime copies.

- [x] Check the frozen Table::new inline stack-overflow path against its pending MIR reservation. Replay the shared overflow interface with the x86 runtime-stub proof and the Grace guard in both AnTT kernels.

- [x] Replay the native forward-copy and repeat runtime paths and the Table::new epilogue through shared instruction simulation. Check that actual Table::new MIR starts with a stack reservation.

- [x] Check the native Table::new result against the actual linked MIR declarations and indirect-return ABI. Replay with arbitrary saved return address and independently writable stack and result ranges.

- [x] Match the complete captured MIR lookup, layouts, and function entry for Table::new. Replay the native constructor with any saved return address. The constructor proof has explicit frame, output slot, and text premises.

- [x] Carry the same host page width through the linked unmap routine, call plan, and process settlement. Prove reached grant, release, retained release, and remap replies against the shared MIR effects. Direct release now reaches the same source-step and resumption proof as x86.

- [x] Replay shared reservation ownership through local MIR operations, stack allocation and cleanup, and the local loads and stores used in I/O transfers. The existing x86 callers use the original witness projected from these proofs.

- [x] Replay how the shared chart preserves host reservations through ordinary and idle instructions, cache updates, trace changes, and ordinary and early store-buffer landings. The source-local and I/O transfer extension is queued for exact replay.

- [x] Check host-page reservation transport for grants, whole-map release, empty retirement, and remap from the actual reached MIR call. These rules derive release geometry using the named whole allocation in the shared state and return ownership in the resulting chart.

- [x] Prove from the ARM64 syscall classifier and initial task shape that no reached shared process requests discard or advice. Prove shared single-threaded delivery and exclude thread-service admission from the existing no-spawn verdict and reached source state.

- [x] Cover both modeled replies to a reached ARM64 unmap under the matched-process premise. Use the mapped reservation to bound the native request and exclude the invalid reply.

- [x] Check page-width-aware MIR step and refusal accounting. Derive delivery over padded pages from a no-spawn proof and the reached shared state. Retire zero-byte source mappings without an SVC or changes to other live reservations.

- [x] Derive the existing prefix and fair-run refinement from a loader witness and a per-step simulation at the chosen host page width. Use the same proof with the x86 instantiation.

- [x] Check the linked ARM64 munmap stub against the host page width and its ignored return value. Simulate ENOMEM through the shared charged unmap transition, preserving all mapped addresses and native memory. Obtain whole-mapping evidence from an awake reached MIR state given its source verdict.

- [x] Use one shared remap proof for legacy releases and host-rounded whole reservations. Establish aligned ownership after a remap in both returned states, and check native ARM64 remap success and refusal at the host page width.

- [x] Establish reservation ownership at loader startup and through the shared grant and whole-release transitions. Prove that other live reservations remain owned whether physical pages are removed or retained.

- [x] Use the shared process map and unmap transitions for the rounded reservation. Replay the generic exact-table pruning bridge for reached whole releases, and the corresponding mapping-budget behavior proof, in both kernels.

- [x] Prove shared grant and release of rounded host reservations. Carry the existing whole-allocation rule through source adequacy and the staged linker. Both stock kernels checked the dependency closure with no axiom allowance.

- [x] Replay the shared whole-allocation witness from the heap token through the optimizer. Check that a permitted partial source unmap cannot use that witness for a rounded Grace release.

- [x] Share the Linux unmap transition. Replay the existing x86 executable theorem and the ARM64 reached-dispatch proof for a rounded 64 KiB release in both kernels.

- [x] Derive buffer separation for the recorded mixed first-header configuration and of its successor and remote-free word. Replay in both kernels.

- [x] Derive buffer separation for the recorded mixed first-header configuration and prove that the constructor returns with an occupied allocator bin. Replay both claims in both kernels.

- [x] Derive the first warm TLS slot, arena inputs, and queued page from the reached cold output allocation, then preserve them through the recorded mixed first-header prefix.

- [x] Complete both later cache-miss block transitions under the same allocator contract. Replay installation, block decoding and following-header reentry with the other live cache preserved under the recorded placement premises.

- [x] Under one allocator contract, return a live, MIR-encoded fixed or dynamic table pair through the second or third medium page. Replay the reached native constructor return in both kernels.

- [x] Return the second or third attached page from the shared native queue and bin path. Replay the saved-register restoration and earlier-descriptor preservation in both kernels.

- [x] Replay the existing x86 `is_executable` theorem after extracting the shared mapping proof.

- [x] Use the shared medium-page geometry and metadata reset to reach the queue stage for a third page. Replay from the linked allocator entry with two occupied pages in both kernels.

- [x] Replay the same `mmap` reservation, refusal, and grant lemmas through the x86 Linux proof and the mapped Grace ELF path in both kernels.

- [x] Activate the next medium page on the native later cache-miss path. Check the selected descriptor, flag writes, live-page count and preservation of bytes outside the changed metadata and stack.

- [x] Complete both first cache-miss transitions from a parsed native header with both caches initially empty. Share the warm allocator and block proof interfaces, and preserve the reached trace and next-header invariant under the recorded allocator and layout premises.

- [x] Complete the native stream transition after a reached fixed miss with an empty dynamic cache. Derive the ready-state invariant at its own following header from the actual native commit and refill.

- [x] Share the fixed stream outcome proof across the first and cached native paths. Carry the reached no-clone-attempt trace and require the ready-state invariant at the actual resumed header.

- [x] Replay the first fixed stream step from the reached native heap-table return, including the next header on nonfinal success. Add the shared induction lemma for carrying allocator facts across the selected transitions.

- [x] Use the shared dynamic refill and codec proof after the reached first dynamic allocation. Recover the protected input and output and guarded frame from the native state, and obtain the codec equation through the HCLEN and symbols paths.

- [x] Install the reached dynamic cache and stage the HCLEN reader. Run the fixed constructor return through its linked Code::set and fill routines, install the fixed cache and reach the shared symbols call. Check preservation of input and output across allocation under buffer separation.

- [x] Bind the heap bytes at both reached constructor returns to the existing MIR Table::new proofs. Carry the queued-page premise from the parsed header and retain the caller and protected heap cells along the same native trace.

- [x] Check the shared native allocator handoff and table return for both decoder callers. Given the queued-page metadata at unlink, carry the allocation owner and restore the caller stack and input operands.

- [x] Reach the native warm allocator from either parsed Huffman cache miss. Derive both nested frames from the guarded reserve and carry the caller slots and TLS arena through a trace with no clone attempts. The warm arena shape remains a premise.

- [x] Run the shared stream induction on the reached native decoder across arbitrary block sequences, under the two explicit cache-miss step premises. Carry the cache words and heap layout through the iterations and retain evidence of no clone attempts on the resulting decoder trace.

- [x] Bind the warm dynamic native result to the same stream induction. Check the native cursor against the codec outcome and carry the reached trailer, rejection, output-capacity, or next-header state through the transition.

- [x] Supply the actual stored, cached fixed, and reserved transitions of the shared decoder induction. Pair native trailer states and error exits with the codec outcome, and retain proof of no clone attempts on these traces.

- [x] Derive strict input bit progress on successful native stored, fixed, and dynamic blocks. Carry the resulting fuel bound to the next header and compose pure or otherwise checked process traces with their no-clone-attempt proofs.

- [x] Preserve either an empty or live fixed cache through warm dynamic decoding and its following header. Both cases use the same native table, symbol, commit and refill proof.

- [x] Carry the cached fixed block directly from a parsed header to the following parsed header. Keep either an empty or live dynamic cache, both decoder cache slots, the guarded stack, constants, and buffer bounds on the same trace as the stream equation.

- [x] Run the native stored branch from the parsed header and carry its state to the following parsed header. The copy and refill preserve either empty or live Huffman caches, the caller words, linked constants, stack reserve, and input and output bounds.

- [x] Derive the warm dynamic caller directly from a parsed native header and the live cache. Use the reached guard, Code object, wire bytes and constants to run native dynamic decoding and retain both live caches at the following parser result.

- [x] Enter a cached fixed block directly after a native dynamic block. Carry the caller slots, stack reserve, linked constants, bounds, live table, and committed output into the parsed next header under the recorded premises. Check the fixed stream equation against those same reached bytes and bit position.

- [x] Carry the live fixed Huffman table and its decoder slot through the native dynamic header, table construction, symbol loop, and successful nonfinal output commit. Retain both tables through the following header refill under the stated disjoint memory and live-cache premises.

- [x] Run the following native reader after first fixed-table construction, with the installed native table and retained input and caller backing. The warm fixed and dynamic paths reuse the same coded-commit and header-refill interface.

- [x] Run the actual following header read after a successful nonfinal dynamic block. Carry the original source slot, guard, permissions, and live output through both Code calls, the shared symbols loop, and result commit. The same reader continuation covers wide and short refills.

- [x] Compose the wide and short header reader with the actual native block dispatch. The four block types reach their linked branch sites, and the reserved branch agrees with codec rejection. The stored branch now runs the following native reader with retained caller backing under the stated memory premises.

- [x] Carry the decoder stack guard and low caller locals through a successful native coded commit. Compose the warm fixed block with the following linked header read, including both refill routes and native truncation, under the stated live-cache, frame and buffer premises.
- [x] Check the next outer header on both native refill routes. A decoded header reaches the linked block-type dispatch with the original source slot, live input and output, stack backing, and cache words. Truncation matches the codec rejection. The framed reader segment lifts to a Linux trace with no clone attempts.
- [x] Reuse the dynamic proof after a live cache hit at 0x4193c0 and after the linked dynamic constructor return. Recover the caller frame and input registers, then carry the checked stream result and backing to the next header under the stated input, stack and allocation premises.
- [x] Start the linked dynamic proof at the first refill. Carry the live input registers, permissions and stack through the HCLEN path and the same stream result into the nonfinal next header. Check the cursor, count and output bounds there under the stated input and stack premises.
- [x] Carry the measured dynamic Code-call state through table construction, the shared symbol loop, and reentry at 0x418c48. The checked branch preserves the live dynamic table and cache, the fixed cache word, original input, and caller backing under the reached-state premises.
- [x] Rejoin the next header from first fixed construction at 0x419798. Carry the installed fixed cache pointer and native table, retain the dynamic cache word, and connect the same committed reader to the Deflate stream equation. Lift the linked coded outcomes into the process model with no clone attempts on the framed pure segment.
- [x] Compose the native warm fixed-cache branch at 0x41972c with the linked symbols loop and result commit. On success, the stream equation and next header describe the same state, with live input, output, stack, and cache backing under the recorded premises.
- [x] Preserve the upper decoder stack, including both cache words, through successful fixed and dynamic symbol execution and result commit. Supply the next-header reader and backing for nonfinal coded blocks under a live stack and the stated input separation and clearance.
- [x] Prove the fixed and dynamic symbol invocation preserves disjoint live input and native Huffman table bytes on success. The check covers the original linked prologue, first refill, the fast and slow symbol paths, and return to the saved decoder caller under the recorded memory premises.
- [x] Carry the caller memory footprint of a stored block into the shared next header. Positive and empty copies share the effect. The proof retains the native reader, input and output backing, disjoint Huffman table bytes, and the saved caller cache words under the recorded separation premises.
- [x] Replay one proof from the native stored-block dispatch for nonempty copies, empty payloads, missing LEN/NLEN or payload bytes, bad complements, and insufficient capacity. The theorem checks the existing Deflate stream equation and lifts this segment to the process model with no clone attempts.
- [x] Derive the native stored LEN/NLEN wire bytes and payload slice from the original input region. The proof checks the linked addresses and endianness and follows the bad-complement branch through the decoder error join.
- [x] Check the native short LEN/NLEN branch and empty stored block. Short length fields reach the normal malformed-input join. Empty blocks skip the copy, preserve all output bytes, and advance to the next header or trailer at the checked byte cursor.
- [x] Check the stored-payload bounds that follow a valid LEN/NLEN pair. The real native short-payload branch writes the malformed-input tag at the decoder error join. Capacity exhaustion writes the capacity reason, and the stream proof gives the corresponding lower bound.
- [x] Check a live fixed-table cache hit through the original linked branch, symbol loop, decoder reply, and Deflate stream contract. The proof reuses the same loop and result commit as first construction and starts with an explicit cache and memory-backing invariant.
- [x] Match first fixed blocks against the shared Deflate stream contract. Check both native reply sites with one dispatch proof and carry the original final bit through the fixed caller. A successful fixed block supplies the output and next bit position. Rejections agree with the codec or establish the output capacity bound.
- [x] Use one checked symbol loop for fixed and dynamic Huffman blocks. The fixed constructor supplies the shared memory invariant, and the checked segment runs from the actual constructor to the saved caller without a host call. Stack and disjoint buffer backing are explicit premises.
- [x] Connect the compiled fixed-table constructor to the shared native symbols model. The constructor supplies the native code and root data for all 288 literal and length symbols and all 32 distance symbols. Both kernels check the first native root lookup against the shared codec.
- [x] Share the next-header proof across stored and coded blocks. Check both refill routes from the stored backedge and match the native LEN/NLEN failure with stream rejection. Native table preservation now uses the physical 288-slot limit.

- [x] Check a committed fixed wide-literal block against the recursive stream. Reuse its native output and reader-position proof and carry the existing symbol-count codec proof to the stream’s bit-based fuel. Arbitrary fixed matches and short refills still need the shared symbol loop.

- [x] Check a positive native stored block against the recursive stream and tie its committed byte cursor to the next bit position. Reuse the same stream equation for dynamic capacity failure and prove that later blocks preserve its output-size lower bound.

- [x] Reuse the native null decoder return to reach Linux exit status 2. The proof takes the reached input capacity, caller frame and cache-absorbed large release premises. The audited trace preserves stdout and has no clone attempt.

- [x] Route a rejected trailer through the native error branch. Check the zero-capacity path and the large-output return after the supported cache-absorbed release. Both use the actual null-result store and the shared decoder epilogue.

- [x] Join both quiet local cache releases through the native trailer entry. Share the fixed release body and check the stream composition theorem over the existing codec fuel. The induction still needs per-block and zero-fuel premises on reachable states.

- [x] Use one checked checksum and Linux exit continuation after fixed or dynamic cleanup. The final dynamic path carries the exact native footer across the empty-fixed-cache branch and through the trailer, stdout, and modeled exit under the recorded premises.

- [x] Reuse the quiet retirement proof through the dynamic call’s linked return to the fixed-cache check. Both kernels check the post-store retirement metadata, native footer, exact output window, and bit position relation on the selected quiet page.

- [x] Share the native release stores and remaining-count test. Both kernels check the final dynamic route on a locally owned page with one used node through entry of the common retirement function, with the footer and output window intact.

- [x] Share the fixed and dynamic bin lookup, owner load and comparison, and page-flag proof. Both kernels check the final dynamic route to its first local release store with the output window and footer intact.

- [x] Reuse one checked native setup proof for fixed and dynamic cache release. The final dynamic block reaches the live local cache path and preserves the exact footer values and output window under the stated reached-state premises.

- [x] Complete the short next-header refill using the shared native helper and its actual linked return. Both kernels check both refill routes and show that the native truncated-header branch agrees with stream-parser rejection. The checked short path stops at the truncated-header handler on failure.

- [x] Resume the next native wide header from the committed nonfinal dynamic block reader. Both kernels check the new cursor bound, the previous codec result, and preservation of the output prefix and its length. The short branch records the exact input bound and committed reader.

- [x] Lift one linked dynamic block into the single-thread Linux process. Both kernels check that all block outcomes return control without a clone attempt, and every bounded native CPU prefix of the trace has no syscall. The lift connects to a checked process prefix.

- [x] Start at the linked allocator return, restore the native caller arguments, install the heap table, and run the same dynamic stream step. Both kernels check the guard and memory transfer from the supplied reached allocator facts.

- [x] Run the reached dynamic cache hit through the shared stream step. Both kernels check how the cached route preserves the original output window and supplies the HCLEN base and extra-bit data from the loaded ELF cells.

- [x] Derive the dynamic caller backing from the admitted native memory ranges and saved arguments. Both kernels check how the symbol routine, fast decoder, and repeat copy take their native frames from one guarded 3,984-byte stack reservation.

- [x] Connect the original parsed header and linked dynamic block to one shared stream step. Both kernels check malformed-input rejection and selection of either the final result or the recursive decoder on the advanced reader and output prefix. The proof takes the live backing at the first refill.

- [x] Preserve the actual saved three-bit block header through the shared symbol loop and return. Both kernels check that the successful native dynamic-block decision uses the final bit from the slot carried through the first refill.

- [x] Prove the saved-header frame effects across both code calls, the symbols call, and the first symbol refills. The slow backedge preserves the same caller region.

- [x] Carry the native three-bit header from the first refill through HCLEN and into the literal-code call, with the call’s actual stack offset.

- [x] Compose the original-output dynamic block result with the shared stream codec under the saved-header premise. Check malformed-input failure and the continuation or final result selected by the parsed header.

- [x] Anchor the dynamic codec proof to the output prefix at the first native refill. The header and length paths preserve the actual output window through the start of symbol decoding.

- [x] Relate the linked dynamic block outcome to the existing decoder. Check the success, malformed-input and insufficient-capacity outcomes against the codec using the saved output prefix at the literal-code entry.

- [x] Replay the whole linked dynamic block from its first refill with one reached caller-backing premise. Both refills, header and length rejection, and symbol dispatch use the actual native frame effects.

- [x] Carry the live caller and table backing from the HCLEN fill through the complete length decoder. The theorem derives the reached literal-code backing and reuses the linked block proof.

- [x] Carry the returned heap table, saved bit reader, and restored frame through the linked cache install to the first dynamic refill, under the documented wire, ELF data and guard premises.

- [x] Reuse the verified constructor from both decoder cache misses. The dynamic cache miss executes the first allocator alignment retry and returns both encoded tables to the decoder under the documented allocator and mmap premises.

- [x] Follow the linked dynamic cache miss into the shared table constructor and prove that its saved return address leads to the dynamic decoder.
- [x] Derive the literal-code call frame from the guarded reservation and transfer the caller resources through the native call. Prove the length-loop exit owns those resources separately.

- [x] Derive the reached HCLEN fill arguments, exact wire bytes and reader state from the completed width constructor. Run the linked length decoder through its literal-code call or rejection.
- [x] Compose the dynamic block from the first native refill under the reached literal-code backing premise. The theorem calculates when to take the wide or short refill and covers the truncated and invalid dynamic header paths.

- [x] Carry the physically saved block reader through decoded dispatch and cache-hit staging, then run the complete initial header.
- [x] Install the constructor's non-null return in the empty holder and run the same header from the native return site. Prove the constructor's own preservation and backing separately.
- [x] Lift checked pure header traces into the process model and rule out clone attempts on those traces.

- [x] Check the initial short refill through the same callee used by the HCLEN width loop, then check both refill routes through the initial count decision.
- [x] Show that fewer than 14 returned bits means the reader is at the end of the input. Connect that case to the native failure tag and the codec's truncated-header result.
- [x] Check the native table-cache test through cache-hit staging and through the cache-miss allocation call.

- [x] Replay the first wide dynamic-header refill to the shared reader join. Check that the two native eight-byte readers have identical encoded instructions and reuse the counted trace.
- [x] Start at the first wide refill test and reach the linked HCLEN constructor for in-range counts. Check the ELF failure tag and codec failure for both out-of-range counts.
- [x] Check the short-refill caller's argument setup and returned-word copy at the initial dynamic-header call site. The helper execution at this stack layout remains an open composition step.

- [x] Read the three dynamic-header counts in the linked ELF with 14 buffered bits and valid counts, then run the HCLEN width loop and linked constructor under the same reached backing. Both kernels replay the four new named results with no axioms.

- [x] **Pin and test the ELF on Grace.** Pin the ELF, toolchain, and captured MIR. Run the same bytes on Grace with 64 KiB pages against independent valid, corrupt, truncated, boundary, and I/O fixtures.
- [x] **Check two launch-to-exit paths.** Replay the mixed fixed/stored input and immediate EOF under their stated host and runtime premises. Check raw thread-creation requests on the covered paths.
- [x] **Check the dynamic distance table constructor.** The accepted native call returns at `0x41e330` with a table satisfying the codec’s `Filled` contract. The proof derives the canonical-code witness from native fields and takes the caller’s backing, stack, and code-field facts as premises.
- [x] **Check the dynamic literal/length table constructor.** The accepted native call covers all 15 widths and returns at `0x41e3bc` with a table satisfying `Filled` under the recorded backing, stack, and code-field premises.
- [x] **Check the first dynamic byte and decoder returns.** Replay both initial refill paths and direct and linked literal/length lookup. Under the stated stack, table, buffer, and output-space premises, check the emitted byte and next root preload. Replay end of block and short input to the saved caller.

- [x] **Check dynamic near backreferences.** Replay direct and linked distance lookup, numeric fields, copying for distances 1 through 31 with at least 64 bytes of slack, and decoder resume. Prove agreement with the existing codec on the input fields, output, and next stream position under the recorded premises. The fixed and dynamic paths share the copy and resume proof.

- [x] **Check dynamic backreferences with short output slack.** When the match fits and leaves fewer than 64 bytes in the output window, replay the native scalar loop through resume. The copy reads preceding bytes from the live window, including bytes written earlier in an overlapping match. The proof agrees with the shared codec on the output prefix and next stream position under its stated premises.

- [x] **Check all successful in-window dynamic backreferences.** The padded far loop handles distances of at least 32 when the copy has the required output slack. Its proof checks both scratch transfers, overlapping references, and the bound on padded writes. The far, near, and scalar branches share the codec transition and resume at the same decoder instruction. Replay both kernels with the archived inputs.

- [x] **Check dynamic matches that exceed output capacity.** The linked symbols routine returns reason byte 1 to its caller. The checked codec theorem shows that any successful output from the same dispatch would exceed the window. This result takes the reached-state premises in the proof and has replayed in both kernels.

- [x] **Check malformed dynamic backreferences.** The exact linked routine returns reason byte 0 for a reserved or missing distance symbol, a truncated distance field at EOF, and a distance beyond the output history. The proof checks failure in the shared codec at the same input position, given the recorded native frame, tables and padded reader view. Both kernels replayed the result from a clean cluster checkout.

- [x] **Check the dynamic loop boundaries.** A successful symbol can take the shared slow backedge into the next wide or short refill, with the dynamic tables and caller frame carried to the next dispatch. The fast-call entry preserves the same live table and calling context under its eligibility checks. Both kernels replayed these boundaries. The short-refill checker archive and reproduction command are in the published bundle.

- [x] **Check one complete fast direct-literal iteration.** The proof derives that the cached dynamic root agrees with the refilled input, checks the native byte store, and compares the updated output and reader to the shared codec. The resulting reader carries enough of the padded word for the next root lookup. Both kernels replayed the result.

- [x] **Check consecutive fast direct literals from the linked call.** The proof uses the shared callee setup and bounds, reestablishes the decoder state after each byte, and composes the codec transitions. Both kernels replayed the theorem through the next applicable loop branch under the recorded premises.

- [x] **Check fast direct-literal budget returns and linked selection.** Both kernels replay the exact return when the input or output budget runs out, including the returned reader, output prefix and restored frame. The native linked-root path reaches the common dispatch with the loaded table word. The process theorem rules out raw thread requests on its checked direct-literal trace.

- [x] **Check repeated fast literals with linked table entries.** The same loop proof covers direct and linked entries. Both kernels replay the live table read, emitted byte, updated reader, and next root under the stated table, frame and buffer premises.

- [x] **Check the fast return to the slow decoder.** When a literal run reaches the input or output limit, both kernels replay the return and the slow wrapper through the refill header. The theorem derives the saved caller descriptors and carries the native reader, output prefix, tables and buffer backing under the stated premises.

- [x] **Check the fast end-of-block return.** From a reached fast literal prefix and the live table, both kernels replay the end-symbol lookup, bit consumption and both ABI returns. The block decoder receives the output prefix and remaining reader state required by the shared codec under the recorded premises.

- [x] **Check fast reserved literal/length errors and fast distance lookup.** Both kernels replay the malformed result through both returns to the block decoder. For a valid length symbol, the match proof reaches the actual direct or linked distance entry with the reader, tables, and native frame intact.

- [x] **Check fast match preparation and copy instructions.** Both kernels replay the length and distance numbers, history check, advanced reader and next root. The six native 32-byte transfers use the same checked step theorem as the slow far loop. The proof records the output bound and the remaining composition obligations.

- [x] **Check the fast repeat-copy path.** Replay the native threshold and distance branches, the linked repeat call, and return to the fast loop header. The proof checks output bytes, the resumed reader words, and the codec transition under its stated frame and buffer premises.

- [x] **Check the fast inline-copy path.** When the run fits within the distance and 32 bytes, replay both native transfers and the return to the fast loop. The proof checks the padded write bound and the logical output prefix and reader required by the codec.

- [x] **Check the fast distance failures.** Replay the reserved or missing distance entry and the distance beyond the output history. Both branches return reason zero through the shared packet copy and the block decoder’s caller interface. The proof establishes matching rejection by the codec.

- [x] **Check the fast far-copy path.** Replay the 64-byte loop, including overlapping history, padded stores and the logical output end. Fast and slow share the checked proof of termination, bounds and codec output. The fast proof reaches the next symbol under the recorded frame and window premises.

- [x] **Compose repeated literals and matches in the dynamic fast loop.** Replay the full invariant after every successful branch, including the nested repeat frame, live tables and next Huffman root. Check termination at a budget limit, end-of-block or malformed symbol under the recorded fast entry premises.

- [x] **Connect the linked fast call to each continuation.** Start at the slow wrapper’s reached More branch. Replay the fast call and mixed loop, then either reach the slow refill header when a budget runs out or return the end or malformed-input result to the block decoder.

- [x] **Carry fast budget returns through the next refill decision.** Replay the shared wide-or-short native gate from the actual fast return. It preserves the codec prefix and carries the reader, saved caller registers, and live tables and backing to the selected branch.

- [x] **Check both slow refill reads in one proof closure.** The checked short and wide reads return the same cursor, padded bit view, live tables, caller frame and output-window invariant. The result also applies to the actual fast-budget return into the slow refill selector.

- [x] **Check the slow End and invalid main-entry returns against the codec.** From either refill, the proof checks the end marker, the returned reader, and the unchanged output prefix. The native reason-0 paths for truncated and missing or reserved main entries agree with codec rejection.

- [x] **Check a full slow literal iteration.** From the common refill state, the native byte store and preload advance the codec and carry the caller frame, live tables, and reader and output bounds. The slow backedge restores the invariant at the next lookup after either refill, under the recorded scratch and backing premises.

- [x] **Check the slow literal capacity error.** When the output is full, the linked routine returns reason byte 1 before the store. The shared codec proof shows that any successful continuation would require a larger output window.

- [x] **Check a full slow match iteration.** Scalar, near, and far copies return the same continuation as a literal. The proof carries the caller frame and input and table backing, then checks the route to the next root lookup through either selected refill under the stated slow-backedge and scratch premises.

- [x] **Check one dispatch for all slow dynamic symbols.** Both kernels replay the same theorem for a literal, match, end marker, malformed input, or full-output return after either refill. The continuation for a successful symbol advances the codec and consumes input bits.

- [x] **Check the fast route from the shared More state.** Under the native eligibility and backing premises, both kernels replay the fast call through either refill, an end-of-block return, or malformed input. The short-refill stack backing follows from the fast stack and preserved permissions.

- [x] **Check one combined native symbols iteration.** A single theorem starts after refill, dispatches the symbol, and checks the actual slow or fast successor or terminal return. Every reentry advances the bit position and preserves the codec continuation under the recorded backing premises.

- [x] **Prove repeated dynamic symbol steps under the shared return premise.** The checked induction preserves the reader and backing across slow and fast iterations and stops with End, malformed input, or output capacity exhaustion. The constructed loop trace has no host transitions. The loop now takes the linked caller site as an argument.

- [x] **Share the native result copy and epilogue across both callers.** Both kernels replay the same proof for End and Err at each caller's result slot and return address. The linked dynamic call and its prologue give the dynamic return context under the stated caller stack bound.

- [x] **Use the real dynamic symbols call and return layout.** Both kernels replay the prologue, both first-refill paths, and the complete symbols loop to the dynamic caller’s return address and result slot. The checked trace uses the recorded reader, frame, and backing premises.

- [x] **Connect accepted table fills to the dynamic symbols loop.** Both kernels replay the actual constructors and pass their table witnesses into the linked symbols call. The existing codec contract supplies the meaning of the result. This starts at the accepted constructor entry with code lengths and backing established.

- [x] **Check both dynamic table-guard outcomes.** From the linked distance code return, both kernels replay rejection to `0x41b778` or the accepted table fills and the symbols loop. The proof uses both code measurements, the reader, and the backed input, output, and stack.

- [x] **Consume the dynamic symbols reply.** Both kernels replay End through the shared commit and final-block gate. They replay both error reasons to the decoder’s common error branch and preserve the distinct codec conditions. This checkpoint assumes the reached frame, saved final bit, and window backing at the return.

- [x] **Compose the native dynamic block after the distance-code return.** Both kernels replay accepted and rejected table guards, the native fills, the symbols loop, and the caller dispatch in one host-free trace. The proof derives the stack permissions at the final reply. It starts with measured codes and the recorded reader, frame and buffer backing.

- [x] **Check a full decoded `Code::set` call for either alphabet.** Both kernels replay the actual entry at `0x41f4c8`, copied lengths, listing, histogram, canonical counts, and linked return. The proof keeps both the caller frame and the checked cells outside the object and callee frame. Its premises describe the backing and the decoded source slice.

- [x] **Run both linked constructors and the entire native dynamic block.** The literal/length object survives the actual distance call. Both kernels replay the guards, fills, symbols, and dispatch using the measured code objects and the preserved reader and output state.

- [x] **Connect the HCLEN length reader to the dynamic block.** The reader supplies the native arrays, their codec bounds, and the actual saved bit position. Both kernels replay the whole span from the accepted fill through block dispatch with no host calls, under the recorded backing premise for the reached literal constructor.

- [x] **Carry the stack reservation into the reached dynamic constructor.** Both kernels check the saved caller frame and reader, derive the code-slice permissions, and obtain the nested `Code::set` frame from the guarded decoder reserve. The CPU prefix theorem extends the host-free certificate to every prefix of the checked span of the same or shorter length.

- [x] **Check the linked HCLEN constructor from completed widths.** Both kernels follow the actual `Code::set` call, canonical counts, return and header guard. The proof preserves the saved reader and checks both the fill call and rejection under the reached stack, code backing and width premises. [Checkpoint 247](https://github.com/Aphoh/rattle/commit/d04060dd9ebb48c170e3000854cacb1c4386e928)
    
- [x] **Derive the HCLEN width bounds and check the short-refill ABI.** The native loop starts with zeros and writes values modulo eight. The constructor consumes that invariant. Both kernels check the short branch, argument setup, and result copy around the existing refill helper. [Checkpoint 248](https://github.com/Aphoh/rattle/commit/b4db47daa9cbfe817ad2d087e75f03bd7486c907)
    
- [x] **Check the linked HCLEN short refill through the width decision.** Both kernels replay the shared native refill body and its return. A complete three-bit field reaches the next width read. Exhaustion reaches the header-failure tag and agrees with codec rejection under the readable suffix and stack premises. [Checkpoint 249](https://github.com/Aphoh/rattle/commit/8b87558616012e18d0d24676d90ba48647b7389b)
    
- [x] **Prove the complete HCLEN width loop and linked constructor.** Both kernels replay from the reached native state after count-field decoding, including wide and short refills, the preserved reader, canonical-code construction, and rejection. The statement assumes backed stack, input and code storage. [Checkpoint 250](https://github.com/Aphoh/rattle/commit/b0b7e5db61cfe2ab47982a5965685c83de48a520)

### Remaining work

- [ ] **Run the second Huffman allocation in either order.** Check the next page selection, page initialization and ownership, and return of the second native table. Preserve the live first table throughout. Replay both fixed-to-dynamic and dynamic-to-fixed cache misses through the chosen next-header state.
- [ ] **Derive the allocator invariant from the process.** Connect the real input and output allocation paths to the warm arena and queue premises, and preserve the invariant across stored and coded blocks. The initial native decoder theorem must take its allocator facts from the reached launch and modeled kernel replies.
- [ ] **Close the decoder loop and size retries.** Supply the remaining native cache transitions to the checked induction. Connect trailer validation and output-capacity results to the actual reallocation and retry loop from the unmodified source. Replay successful, malformed, short-input, and insufficient-capacity paths.
- [ ] **Close Linux I/O, cleanup, and exit.** Feed the reached decoder result into stdout or invalid-stream handling and prove which heap allocations are released and which exit status is observable. Cover the existing contract’s modeled I/O error alternatives.
- [ ] **Prove single-thread execution for every admitted run.** Carry the checked absence of raw `clone` and `clone3` attempts across the whole trace, including startup, allocator replies and cleanup. Show that the proof needs no inter-thread ordering.
- [ ] **Prove the pinned ELF implements the existing contract.** Compose the captured MIR and loaded ELF proofs with the reached Linux process behavior. Replay the end-to-end theorem in both AnTT kernels without holes or additional axioms. Confirm the exact ELF hash against the Grace fixture results and publish the reproduction commands and assumptions.

**Allocator proof boundary.** Reuse Rattle’s heap ownership, alignment, zeroing, and release contracts for both architectures. Derive the ARM64 TLS, queue, frame, and 64 KiB mapping facts in the native-to-shared refinement. The decoder should consume the shared allocator result after those facts have been discharged.

The [reusable checker and shared runtime contracts](https://github.com/Aphoh/rattle/issues/93) have their own checklist. #91 links both tracks.

## What exists

The same bytes ran natively on Grace. Independent fixtures cover valid, corrupt, truncated, and boundary inputs and I/O failures. Both AnTT kernels replay audited proofs for the loaded ELF and startup. The replay covers portions of I/O, allocation, stored blocks, checksum, and fixed Huffman setup. These proofs state their frame, memory, or runtime premises. The whole decoder contract and universal no-thread result remain open. [Proof and premises](https://github.com/Aphoh/rattle/blob/05e8fd5903b7bcf75b367b2a5c4ca7a025bbc903/rattle/tools/arm64-asm/ZIP-PROOF.md), [native log](https://github.com/Aphoh/rattle/blob/05e8fd5903b7bcf75b367b2a5c4ca7a025bbc903/rattle/tools/arm64-asm/zip-grace/fixture/independent-grace.log)

Checkpoint 74 replayed 101,881 items in both kernels and audited 431 named results with no extra axioms. The checked prefix returns from successful arena initialization to the linked allocator and reaches the large-bin case of the page allocator. The page allocation and the subsequent decoder path still need composition. [Checkpoint 74](https://github.com/Aphoh/rattle/commit/6135cea075d9ac55709457f435aaa4d7ebc55cb1)

The checker track also has a clean both-kernel theorem for the linked `Bits::fill_last` function on this ELF. It checks the captured MIR, the result layout, and the native result using a modeled unread input block. This track must supply the actual caller's memory and reservation results before composing it into the decoder. [Function theorem and premises](https://github.com/Aphoh/rattle/blob/0c5ff090e24a65606d03f06bfb1a4c1c2905fa21/rattle/tools/arm64-asm/checker/README.md)

Checkpoint 76 replayed 103,865 items and 447 named results in both kernels with no extra axioms. Under the fresh-arena premises, the linked allocator now returns from its first sweep after checking all 97 empty-bin iterations. The first of five linked short-refill callers reaches its decoder continuation with the MIR certificate and no syscall transitions. The replay also checks one linked stack restore and return, and a trace rule that still requires the caller to establish and maintain a frame invariant. [Checkpoint 76](https://github.com/Aphoh/rattle/commit/c7705495369a50a0994e26af4d235bcd249edc69)

Checkpoint 77 replayed 104,024 items and 456 named results in both kernels with no extra axioms. A native proof follows the first medium-page constructor to `mmap` at `0x410b50`. It checks the 2 MiB extent in the 64 KiB page model and the modeled success and ENOMEM replies. Returning to the allocator and handling the alignment retry remain separate obligations. [Checkpoint 77](https://github.com/Aphoh/rattle/commit/5938e2b31fcd4264e8c588f5784b5c5fa6ef51a7)

Checkpoint 78 replayed 104,130 items and 463 named results in both kernels with no extra axioms. The first successful 2 MiB mapping returns from the linked wrapper. The proof checks both alignment branches. For an admitted positive placement that is misaligned for the allocator, the composed process reaches the linked unmap wrapper with the original address and request length. [Checkpoint 78](https://github.com/Aphoh/rattle/commit/0c2ce75648d3c1cd70b8e17fe1bbce2bfb4201d2)

Checkpoint 79 replayed 104,187 items and 471 named results in both kernels with no extra axioms. The linked process proof now returns from the unmap and uses the saved remainder at the adjusted mmap syscall. For a 64 KiB-aligned original base, the adjusted extent is exactly 2 MiB plus that remainder. The replay checks the modeled retry replies and the linked return from a successful retry. It takes explicit stack and disjoint mapping premises. The successful segment still needs installation, and the decompression and thread-exclusion theorems are open. [Checkpoint 79](https://github.com/Aphoh/rattle/commit/8395d40196524a9e076a7f92678e8ab5065a3666)

Checkpoint 80 replayed 104,357 items and 477 named results in both kernels with no extra axioms. The linked mapper now has a composed proof from its aligned branch through all three segment metadata stores and the saved-register return to the caller at `0x42cd60`. The theorem takes the aligned writable mapping, disjoint stack, and saved caller frame as premises. [Checkpoint 80](https://github.com/Aphoh/rattle/commit/f285c999277aca1cdad5192db37859469331a9c0)

Checkpoint 81 replayed 104,411 items and 483 named results in both kernels with no extra axioms. It follows the first page constructor from `0x425c44` through the first mmap, unmap, adjusted mmap, and aligned return to `rt_f54` at `0x42cd60`. The proof derives the saved caller words from the linked prologue and the writable segment and disjoint stack from the admitted mappings. It covers the retry shape seen on Grace and takes the stated fresh arena, stack, and mapping-placement conditions. The rest of the page allocator and codec composition remain open. [Checkpoint 81](https://github.com/Aphoh/rattle/commit/b73afbdff2874a7af46de718a1964df0490f7687)

Checkpoint 82 replayed 104,531 items and 489 named results in both kernels with no extra axioms. A linked proof follows `rt_f54` from the nonnull segment return through the five page metadata writes and flag read. It reaches the first of four page header iterations at `0x42ce30`. It takes the shift, dimensions, flag and backed memory as premises. [Checkpoint 82](https://github.com/Aphoh/rattle/commit/c7207825a92d79821ad85eb9d2fab76ee62dc9a7)

Checkpoint 83 replayed 104,564 items and 494 named results in both kernels with no extra axioms. The linked proof now composes from the first page constructor through the Grace retry and into the first page-header iteration at `0x42ce30`. It derives the setup values and preserves the caller frame, then enters the loop with index zero, four pages, and flag one. The page header loop, allocation return, and complete codec and thread-exclusion proofs remain open. [Checkpoint 83](https://github.com/Aphoh/rattle/commit/7bb94c8922c1ae9cb67604bee688f29a849d9e66)

Checkpoint 84 replayed 104,803 items and 500 named results in both kernels with no extra axioms. The native loop proof checks the exact five writes for each of the four page headers, their payload offsets, and the branch out at index four. [Checkpoint 84](https://github.com/Aphoh/rattle/commit/46cdf19fa433a3b07cac3deb456fa30e190fdaf4)

Checkpoint 85 replayed 104,810 items and 502 named results in both kernels with no extra axioms. The composed native process follows the first page constructor through the admitted Grace retry and completes all four page headers at `0x42cef8`. The continuation derives the loop's input registers and writability from the preceding checks. Returning the allocated page, linking the rest of the decoder, and proving whole-program thread exclusion remain open. [Checkpoint 85](https://github.com/Aphoh/rattle/commit/a6b77dfae774353d465d8678b9805560442864a9)

Checkpoint 86 replayed 104,889 items and 506 named results in both kernels with no extra axioms. The composed retry path returns the initialized segment to `rt_f36` at `0x4261a8`. The proof derives the outer saved registers from the actual prologue and restores them with an epilogue proof shared by both medium runtime functions. Attaching the segment to the arena and completing allocation are the next steps on this path. [Checkpoint 86](https://github.com/Aphoh/rattle/commit/037f016f68e7f2dedcbdfffc360c7b9b20773979)

Checkpoint [`10b7b4f5`](https://github.com/Aphoh/rattle/commit/10b7b4f57c45221535f7d1b9c123e5566e52310e) follows the observed retry route through the linked call into the first medium page attachment with the original arena, mapped segment, block size, and bin. It also checks the callee's first-free-page selection under its explicit frame premises. Both kernels checked 104,973 items and 511 named audits with no extra axioms.

Checkpoint [`a4d87157`](https://github.com/Aphoh/rattle/commit/a4d87157dbd55d9fa533e3e410fc87de78bc9579) derives the guarded callee stack and initialized page metadata from the checked caller. It follows the native selection of the first page through setting both ownership flags and incrementing the segment's use count to one. Both kernels checked 105,093 items and 516 named audits with no extra axioms.

Checkpoint [`2ec6063c`](https://github.com/Aphoh/rattle/commit/2ec6063c06252a05ea05c53ba82a9b9c38bd32f3) checks the first medium page's segment-address mask and reaches the native 512 KiB stride spill from the original constructor, for the observed retry route with the mapping below the active stack. The arithmetic model derives nine class-87 blocks from the initialized first-page offset. Both kernels checked 105,189 items and 523 named audits with no extra axioms.

Checkpoint [`73e9677a`](https://github.com/Aphoh/rattle/commit/73e9677ae0ad1f23360cf73d976d7ed6538df483) proves the linked allocator reads the initialized first-page pointer and computes the usable span of 519,680 bytes. It composes that calculation with the original constructor on the retry route with the segment below the active stack. Both kernels checked 105,239 items and 527 named audits with no extra axioms.

Checkpoint [`d065f2ef`](https://github.com/Aphoh/rattle/commit/d065f2ef526fca9cd16c7959a28b48a435504179) composes the constructor with the linked page initialization stores on the same admitted retry route. It derives the writable header and verifies the class-87 page's initial fields, including block size 57,344 and nine reserved blocks. Both kernels checked 105,465 items and 534 named audits with no extra axioms.

Checkpoint [`d5f14e73`](https://github.com/Aphoh/rattle/commit/d5f14e73bb648f778866f0fec031671cab766011) proves the observed retry route preserves the arena ID, sets up the live release-store registers, and executes the segment owner `STLR` at `0x42d1a0`. It uses the single CPU transition and assumes an admitted arena above the spare slot and below the active stack. Both kernels checked 105,524 items and 538 named audits with no extra axioms.

Checkpoint [`a29f089e`](https://github.com/Aphoh/rattle/commit/a29f089e1581d0a4e9214f59013a2d9755e79aa3) carries the used and page-count words through owner assignment, checks the four-page class branches and unfilled counter update, and reaches the linked queue path at `0x42d2b8`. Both kernels checked 105,659 items and 542 named audits with no extra axioms.

Checkpoint [`8e3be559`](https://github.com/Aphoh/rattle/commit/8e3be5599928fecfeb91eb7e5371f5ad22ec795b) derives the empty segment queue from the arena, checks both segment links, and verifies the queue head store through `0x42d334`. It also checks the native attachment epilogue under explicit saved-register and frame premises. Both kernels checked 105,787 items and 548 named audits with no extra axioms.

Checkpoint [`88c394bd`](https://github.com/Aphoh/rattle/commit/88c394bd803c119a420fc44d1d1ed64f6fc6d492) composes the empty-segment-queue insertion with the page's `was_free` update and page-owner store. The owner ID comes from the preserved arena state, and the `STLR` at `0x42d36c` reuses the checked single-CPU release rule. Both kernels checked 105,935 items and 552 named audits with no extra axioms.

Checkpoint [7b0f987c](https://github.com/Aphoh/rattle/commit/7b0f987cdde74a710202ffb2b9d21ec8017fc772) adds the native insertion into the initially empty class-87 bin and follows the attached page through the linked `rt_f55` epilogue. For the admitted misaligned-then-aligned Grace allocation route, the result is the page pointer in `x0` with the actual `rt_f36` caller frame restored at `0x426204`. The proof obtains the saved slots from the real prologue and preserves them through the intervening writes. Both AnTT kernels checked 105,977 items and 559 named results with no holes or extra axioms. The constructor’s return to its allocation caller, block delivery, other allocation outcomes, decoder composition and whole-process thread exclusion remain open.

Checkpoint [7b55671c](https://github.com/Aphoh/rattle/commit/7b55671cd01cd64a6708a6c4ba8b62383b9ae6fb) connects the admitted constructor route to its allocator caller. It preserves the constructor's original saved words through the two mappings and both nested calls, and follows the linked return to `rt_f30` at `0x422588` with the initialized page in `x0`, the original stack pointer, and `x19`–`x27` and `x29` restored. The fresh-arena, guarded-stack, aligned-retry and initially empty bin premises remain explicit. Both AnTT kernels checked 106,042 items and 563 named results with no holes or extra axioms. Block delivery and the whole-ELF result remain open.

Checkpoint [5daed9e2](https://github.com/Aphoh/rattle/commit/5daed9e28e09110a6a69bd28f018bceaa151a6d2) checks the linked allocator from the constructor’s return PC through the choice of a one-block initial refill at `0x422948`. It follows the nonnull page and empty free-list branches, reads the page geometry, and checks the native division and remainder calculation. It takes the initialized header fields and caller spill frame as premises. The next composition must derive those premises from the constructor. Both kernels checked 106,130 items and 569 named results with no holes or extra axioms.

Checkpoint [86087981](https://github.com/Aphoh/rattle/commit/86087981be6fe98d2b982a91b2a683969e039c86) checks the native capacity update, the first block’s null next pointer, installation and pop from the free list, and the used-count update. The theorem puts the actual payload address in `x0` at the allocator epilogue entry `0x422a9c`, with capacity and used count one, and an empty free list. It requires the initialized page fields, writable spill frame and writable payload word. Both kernels checked 106,325 items and 581 named results with no holes or extra axioms.

Checkpoint [f6c098eb](https://github.com/Aphoh/rattle/commit/f6c098eb4883a7d98d3f2693b2db1105e62a6797) joins the real constructor’s admitted Grace mmap retry to the first allocated block at the allocator epilogue. The proof derives the six initialized page words and writable block backing from the mapping and linked stores, carries the caller’s writable spill frame, and produces `second + 4608` in `x0` at `0x422a9c`. It still assumes the guarded starting frame, fresh arena, admitted misaligned first mapping and aligned retry below the stack, and initially empty bin. Both kernels checked 106,368 items and 585 named results with no holes or extra axioms. The allocator’s return to the fallback caller, the remaining allocator outcomes, Huffman composition, and whole-process thread exclusion remain open.

Checkpoint [7c09a93f](https://github.com/Aphoh/rattle/commit/7c09a93f3b5b60c7f858f784ba2fc47002daadf1) checks the admitted large allocation from the real `rt_f30` entry at `0x4221a0` through return to `rt_f29` at `0x421eb4`. It derives the saved slots from the guarded prologue, follows the real empty-bin search, sweep and constructor call, and restores SP, `x19`–`x27` and `x29`. The result is a writable 57,344-byte block at `second + 4608`. Both kernels checked 106,482 items and 589 named results with no holes or extra axioms. The guarded 960-byte frame, fresh arena, and stated mmap placements remain premises. Connecting earlier arena creation and the fallback continuation, other outcomes, whole-process thread exclusion, and decoder composition remain open.

Checkpoint [8c11641c](https://github.com/Aphoh/rattle/commit/8c11641c6aca0355f1bb38645c1246f1e2314801) joins the first local-arena mmap and initialization to the linked fallback allocation, the full `rt_f30` retry route, and both native stores of the result into the fallback stack. It starts at the local-arena constructor entry and reaches `0x421ed8` with the writable 57,344-byte block in the fallback result slot. It derives the arena fields, 64 KiB page state, stack guard and spill permissions across the linked transitions. The initial protected globals and admitted arena and medium mmap placements remain explicit. Both kernels checked 106,563 items and 591 named results with no holes or extra axioms. The TLS registration and fallback return still need composition.

Checkpoint [93030982](https://github.com/Aphoh/rattle/commit/93030982d227e57bbeb43e8957d387e9503c65e2) checks the native fallback from the saved block at `0x421ed8` through the first TLS destructor-registration branch at `0x421f94`. It writes the arena pointer through TPIDR_EL0, prepares the registration flag and destructor address, reads the initial registration state, and preserves the saved block and memory permissions. It assumes a writable TLS range below the guarded stack and an initial registration state of zero. Both kernels checked 106,676 items and 593 named results with no holes or extra axioms. Deriving the TLS premises across allocation, installing the destructor, and composing the actual return remain open.

Checkpoint [c90a064a](https://github.com/Aphoh/rattle/commit/c90a064a9d4ec73960be2c2e190e9f17daec887a) composes the native fallback from its saved result at `0x421ed8` through the first destructor installation and ABI return to `0x41dc90`. It checks the destructor list head, entry address and argument, returns the saved block in `x0`, and restores SP and `x19`–`x27` and `x29`. It requires a writable 208-byte saved frame and writable TLS with zero initial head, state and flags. The saved slots are also derived from the actual fallback prologue. Carrying the TLS and frame premises across the intervening allocation trace remains open. Both kernels checked 106,870 items and 599 named results with no holes or extra axioms.

Checkpoint [1260578e](https://github.com/Aphoh/rattle/commit/1260578e2b78a8f854cece9ece1893ba771e816d) proves that the admitted allocation preserves the fallback caller frame, frame pointer and saved registers, and all 70 bytes at the fixed startup TLS address `0x47eff0`. It derives the zero TLS fields from the loaded ELF and real TLS initialization. The handoff to the native return keeps the block writable and still requires the startup TLS state at allocator entry and the thread pointer equality at the handoff. Both kernels checked 106,912 items and 602 named results with no holes or extra axioms.

Checkpoint [8e8e358](https://github.com/Aphoh/rattle/commit/8e8e3583e2d707c84c321ca1c557d3ee2dac3be1) checks the admitted mmap retry from the native `rt_f29` entry through its return to `rt_f18`. It preserves the actual thread pointer, restores saved registers, and returns a writable 57,344-byte block. The proof assumes the initialized TLS and allocator state, backed stack, and specified Linux mmap replies. Both kernels replayed 107,081 items and 604 named audits with no holes or extra axioms.

Checkpoint [f985558](https://github.com/Aphoh/rattle/commit/f98555894b4e7085f8e2986f990e1e5504339947) extends the admitted allocation trace through the native copies at the `rt_f18` caller continuation. At `0x41df88` the 56,352 heap bytes equal the original literal/length and distance tables on the caller stack. The checked path uses the backed caller frame and an admitted mapping below it. Both kernels replayed 107,157 items and 609 named audits with no holes or extra axioms.

Checkpoint [1cb580e](https://github.com/Aphoh/rattle/commit/1cb580e855bbfa1c0716f7e0745d3c0557c0ad11) extends the admitted trace through the real constructor epilogue to either decoder continuation, `0x419798` or `0x419d78`. It restores the saved registers and stack pointer and returns the heap pair in `x0` with its bytes preserved. The path assumes the saved constructor slots and backed caller frame at allocator entry. A separate lemma derives the slots at the real prologue. Both kernels replayed 107,250 items and 614 named audits with no holes or extra axioms.

Checkpoint [8c9ff21](https://github.com/Aphoh/rattle/commit/8c9ff21cae59069763a98ea4a2c3d18d3553ebf0) connects the MIR-refined empty `Table::new` pair through native staging, the empty TLS cache branch, the admitted allocation retry, and the return to the decoder. The heap objects retain their captured MIR encodings. This trace assumes saved constructor slots and initialized TLS and allocator state at the pair-result point. Both kernels replayed 107,276 items and 616 named audits with no holes or extra axioms. Populating the tables from code lengths in `Tables::set` remains open.

Checkpoint [1183630](https://github.com/Aphoh/rattle/commit/11836303c4ac858f0bd0759d8116db0e299c832f) starts at the native fixed-Huffman branch at `0x41972c`. It derives the saved slots from the constructor prologue, keeps TLS and page mode through both table builders, and returns at `0x419798` with the original decoder stack pointer and the two heap encodings of `Table::new`. The path requires the guarded frame, initialized runtime at branch entry, and the admitted mmap replies. A separate checked startup result establishes the empty cache word at limit setup. Both kernels replayed 107,339 items and 619 named audits with no holes or extra axioms.

Checkpoint [e681cb3](https://github.com/Aphoh/rattle/commit/e681cb3a8a3956e8512a5c08806904dfe86378c0) checks all 288 literal/length and 32 distance length bytes in the root ELF at a 64 KiB launch. A linked continuation from `0x419798` passes the heap arguments to `Tables::set` and goes through its prologue to `Code::set` at `0x41f4c8`. It preserves the existing heap pair and connects the length bytes under intact read-only memory and backed-stack premises. Both kernels replayed 107,448 items and 624 named audits with no holes or extra axioms.

Checkpoint [beff11c](https://github.com/Aphoh/rattle/commit/beff11c6d4d0781097e36a1f6245231ce18b6294) checks both fixed input sizes from the actual `Code::set` entry through the native length copy and return to `0x41f600`. Its destination at offset 1,216 contains exactly the fixed 288 or 32 ELF length bytes under the guarded frame, readable source, writable destination, and separation premises. Both kernels replayed 107,530 items and 627 named audits with no holes or extra axioms. The counting, canonical-word construction, and subsequent `Table::fill` proofs remain open.

Checkpoint [6b05241](https://github.com/Aphoh/rattle/commit/6b05241e94dbaf4efbf1dd95c414fdd71d592d3a) stores the fixed symbol count and checks the linked repeat and copy that initialize all 578 bytes of the coded-symbol scratch array. It reaches the listing loop at `0x41f650` with zero counters and preserves the fixed length bytes and source/count slots. The proof assumes the guarded stack and separate writable code object. Both kernels replayed 107,605 items and 630 named audits with no holes or extra axioms.

Checkpoint [01fcecc](https://github.com/Aphoh/rattle/commit/01fcecc77f8815abe912022094d6eaa67e0d3836) proves the native `Code::set` symbol-listing loop for both fixed inputs. The checker validates every compiled loop iteration, and the induction follows the linked execution to `0x41f6e4` with every input symbol in order and the count equal to the input length. It assumes the backed frame and readable fixed length bytes at loop entry. Both kernels replayed 107,761 items and 633 named audits with no holes or extra axioms.

Checkpoint [df03d3d](https://github.com/Aphoh/rattle/commit/df03d3daf031588e9503ff3a93902c504cd0586d) checks the native histogram initialization and every counting-loop iteration for the two fixed alphabets. At `0x41f7b8` the literal/length counts are 24, 152 and 112 at lengths 7, 8 and 9, and the distance count is 32 at length 5. All other bins are zero. It reuses the stack-relative move and symbolic execution checks from the symbol-list proof. Both kernels replayed 108,044 items and 638 named audits with no holes or extra axioms. Cumulative ranges and sorting still need proofs.

The linked cumulative-count entry and iteration for both fixed Huffman tables replay in both AnTT kernels with no holes or extra axioms. The theorem checks each length from 1 through 15 with an intact frame, a readable and writable code object below it, and the incoming bin and counts for that length. It describes the four native writes and the incremented loop index. The replay reports 108,391 checked items and 643 named audits. Loop induction and sorting remain open at this checkpoint. [Checkpoint](https://github.com/Aphoh/rattle/commit/f854132d0abde19c49dbf1ec44d35785a8e73a7c)

The fixed Huffman cumulative-count proof now composes from the linked histogram at `0x41f7b8` to the sorting loop at `0x41f8ec` for both alphabets. It supplies the native first, used, next, and coded-symbol arrays and their permissions under the recorded frame and code-object premises. The 64 KiB loader also checks all 256 bytes of the linked bit-reversal table at `0x4401f1` against the existing codec specification. Both kernels replayed 108,638 items and 648 named audits without holes or extra axioms. The sorter, populated decoder lookups, and whole-program composition remain open. [Checkpoint](https://github.com/Aphoh/rattle/commit/8fc954dd43c24a00ce1f7146f008f1729ffac3c8)

The fixed Huffman sorter now has a checked native iteration for each of 288 literal/length symbols and 32 distance symbols. Given the measured ranges, current free position, intact reversal table and backed frame and object, it writes the symbol and its bit-reversed canonical word and advances the position and loop index. The checked position map is injective within each alphabet. Both kernels replayed 109,105 items and 652 named audits without holes or extra axioms. Combining the iterations and linking the table into decoding remain open at this checkpoint. [Checkpoint](https://github.com/Aphoh/rattle/commit/cca8ca75772230360194c86c568f7daa2ecc5374)

The linked fixed Huffman measurement and sorting proof now runs from the histogram at `0x41f7b8` to the callee epilogue at `0x41faa8` for both alphabets. It establishes the first and used ranges and the native sorted and wire-word entries for every symbol, with a backed frame and Code object and the exact reversal table. A separate loader theorem establishes that table at launch, and the measured sorting path preserves it. Both kernels replayed 109,213 items and 656 named audits without holes or extra axioms. The callee return, launch-to-decoder composition and thread exclusion remain open. [Checkpoint](https://github.com/Aphoh/rattle/commit/76e458934341bb4a09a798981bb37b6cf092e30f)

The linked fixed `Code::set` proof now starts at `0x41f4c8` and reaches its epilogue with native length bytes, symbol count, first and used ranges, and sorted and wire-word entries. It assumes the checked memory separation, backed frame and Code storage, and exact read-only input data. Both kernels replayed 109,322 items and 661 named audits without holes or extra axioms. This checkpoint also verifies the two fixed epilogues under the live saved-slot premise and the separate second call from the caller's saved distance arguments. Preservation of all live save slots across full construction is the next replay. [Checkpoint](https://github.com/Aphoh/rattle/commit/7d2a69d931cb6f097c44df7e9b1184f6b0c6a116)

Both fixed Huffman `Code::set` calls now have a native entry-to-return theorem. It derives the live saved-register slots from the linked prologue, carries them through length copying, histogram and sorting, and checks the return to either `0x41e068` or `0x41e0a0` with the original stack pointer and callee-saved registers. The exact constructed Code fields are available at return under the recorded entry premises. Both kernels replayed 109,397 items and 663 named audits without holes or extra axioms. Connecting the two calls in `Tables::set`, proving the populated lookup tables and composing decoder execution remain open. [Checkpoint](https://github.com/Aphoh/rattle/commit/7e077d4465e242e4614558dca1179fd17e554d16)

The fixed pair theorem composes both linked Code calls and the native acceptance guards to the first fill setup at `0x41e29c`. It checks preservation of the literal Code across the distance call and connects the fixed arithmetic to the existing codec's sorted-slot and `At` specifications. The thread trace theorem now derives the live link and TLS conditions from launch under successful paired-restore membership in 391 covered ordinary call continuations. Deriving that membership for every reachable restore is still open. Both kernels replayed 109,933 items and 670 named audits without holes or extra axioms. [Checkpoint](https://github.com/Aphoh/rattle/commit/cf7702c5528ea560174966de0edc26c41c87335f)

Checkpoint 123 ([commit](https://github.com/Aphoh/rattle/commit/4695a93cdd10e2ae15ea72dcd0ebd967b232e4fa)) replays 110,537 kernel items in both AnTT kernels, with no axioms in 687 audited statements. It connects the decoder at `0x419798` to the first fixed-table fill setup under the explicit stack, heap and linked read-only memory premises. It checks the first fill call, descriptor, root seed, native widening copy, cursor and limit gates, sorted-symbol and reversed-code loads, and both linked extra-bit arrays. The complete fill loop and decoder from launch remain open. The active-frame proof now derives restore membership when intervening steps preserve the saved slot, with checked process suffixes at three of 76 paired restore sites. Whole-launch coverage still requires the saved-slot invariant for all reachable restores. The pinned executable and recorded 17 Grace fixture results are unchanged.

Checkpoint 124 ([commit](https://github.com/Aphoh/rattle/commit/ca8794c90d18c68fcf28dd51109c25543655cd56)) replays 110,818 kernel items in both AnTT kernels, with no axioms in 694 audited statements. A linked symbol visit now loads the sorted symbol and its extra-bit count, packs the entry, and writes to the root index given by its reversed code, with a witness for the existing `At` specification. It assumes the measured Code fields, the copied Numbers descriptor, the linked extra bits and backed memory. The `Table::new` return proof derives its saved word from the actual paired store and the native write footprints, under the admitted body path premises. Whole-launch slot coverage and complete decompression remain open. The ELF SHA-256 and 17 Grace fixture results are unchanged.

Checkpoint 125 ([commit](https://github.com/Aphoh/rattle/commit/a02b8a18ab36de16bfc807020103f1b39b97940c)) replays 111,165 kernel items in both AnTT kernels, with no axioms in 703 audited statements. The native `Table::fill` theorem now checks entry through return for both fixed alphabets under its stack, Numbers, Code and linked memory premises. It runs all eleven short levels, skips all four empty long levels, and restores the callee-saved registers. All 4,096 modeled root entries have their exact packed fields and unique upstream `At` witness. The `Table::new` native adapter replays using the original prologue and body records, deriving the saved return word. The enclosing decoder trace and complete whole-launch thread exclusion remain open. The same pinned ELF retains its 17 Grace fixture passes.

Checkpoint 126 ([commit](https://github.com/Aphoh/rattle/commit/3391a140dd13be7b37e2426f5a37f00e58c287dd)) replays 111,309 kernel items in both AnTT kernels, with no axioms in 709 audited statements. From the native decoder constructor continuation at `0x419798`, it executes both `Code::set` calls, both `Table::fill` calls, and the successful `Tables::set` return at `0x419808`, under named stack, heap and read-only memory premises. Both initialized native root arrays relate to the codec's `At` specification. The theorem preserves the live caller frame and saved heap pair. The earlier conditional allocator theorem and the rest of decoding still need to be connected to this trace. The same pinned ELF retains its 17 Grace fixture passes. Universal thread exclusion remains open.

Checkpoint 127 ([commit](https://github.com/Aphoh/rattle/commit/f728bc20aa46c23b1986b3b67a5e61150e8fcec3)) replays 111,592 kernel items in both AnTT kernels, with no axioms in 717 audited statements. The first empty-cache decoder path installs the verified pair, enters `symbols`, and arrives at the refill guard at `0x41e490` with the exact reader words and guarded frame. A separate exact segment reads and selects the fixed root entry at `0x41e69c` through `0x41e768`, yielding the upstream `At` witness. Refill composition and the remaining decode path are open at this checkpoint. A fresh native run of the same SHA-256 on Grace CPU part `0xd4f`, Linux `6.12.114+`, 65,536-byte pages passed all 14 independent stdin fixtures and the 524,237-byte stored-growth test. The stored-growth output SHA-256 is `37f775715b193ce36994d2cf4962d61ad88a1522b3036d5f1f2d553e0e55acd6`.

Checkpoint 128 ([commit](https://github.com/Aphoh/rattle/commit/0df40684e3519758b9ca9d26a9b3911da625eee0)) replays 111,904 kernel items in both AnTT kernels, with no axioms in 726 audited statements. Starting from the native fixed-table constructor continuation at `0x419798`, the wide-refill path now reaches `0x41e7cc` after consuming its first fixed symbol. It reads the original eight input bytes under the stated input, stack and allocator premises, derives the upstream `At` symbol, and proves the shifted word, consumed bit count and remaining cursor. Its process corollary takes pure steps with one thread. The exact short-helper call and returned reader copy are also checked. The helper bridge, subsequent symbols and whole-executable refinement remain open. The fresh Grace run is recorded in the bundle manifest.

Checkpoint 129 ([commit](https://github.com/Aphoh/rattle/commit/77b93ad4000cc8e5aaabce71fb5826eea79cfc8d)) replays 112,259 kernel items in both AnTT kernels, with no axioms in 748 audited statements. Under the stated input, stack, and writable-window premises, the wide refill, first fixed literal selection, and native byte store agree with the upstream stream specification. The bundle also regenerates the actual slow-symbols MIR quote and checks its root-index, entry, dispatch, and consumption prefix. Separate checker replays in both kernels cover the exact short-refill call and return, and reject a wrong link register. Match copying, the remaining decoder path, and the all-traces process theorem are open.

Checkpoint 130 ([commit](https://github.com/Aphoh/rattle/commit/50424e5101a5a3e4b6aed863c831f95d9308eeaa)) replays 112,481 items in both AnTT kernels, with no axioms in 763 audited statements. A one-thread process trace now reaches the first wide fixed match's output-end check at `0x41ebb4` from `0x419798`. It requires the recorded heap, stack, reader, linked read-only table and valid length/distance premises. The native trace proves the actual selected distance and its upstream Huffman decode, and computes the exact run and distance. The independent short-refill replay checks the constructor through the first root hit at `0x41e768`. The captured slow-symbols MIR root load now covers any packed entry under its stated memory premise. Match writes, the loop and the whole-program thread invariant remain open in this bundle.

Checkpoint 131 ([commit](https://github.com/Aphoh/rattle/commit/fdfb788baf9e501b257ee683af4461f7e930f3ad)) replays 115,022 items in both kernels, with no axioms in 791 audited statements. The first wide fixed end-of-block path now returns to the actual caller at `0x419b8c` under the logged constructor, memory, stack and reader premises. It proves the saved slots from the actual prologue, exact result fields, and the codec's end result. The match adapter relates the native arithmetic to the codec's `copy_back` continuation. The linked repeat copy completes with its buffer/window premises, valid history, distance 1–31 and at least 64 bytes of slack. The separately checked short-refill path reaches dispatch or the insufficient-bits branch. The remaining copy routes, recurrent decoder loop, dynamic Huffman, launch composition, and all-traces thread exclusion are open.

Checkpoint 132 ([commit](https://github.com/Aphoh/rattle/commit/7ca157ff88b57f9cabfd8f8bd4fe4f93019e034a)) replays 115,449 items in both kernels, with no axioms in 811 audited statements. The separate short-end checker also passed against this exact checkpoint. The wide literal path prepares the next root and rejoins the slow decoder loop when the fast routine is skipped. A first repeat match composes the real capacity and distance guards, the linked copy, and the normal continuation payload under the stated history, slack, and memory premises. The dynamic header proof checks HLIT, HDIST and HCLEN from the refill join, advances the actual reader by 14 bits and relates the result to the existing header specification. The complete launch-to-exit proof and the all-traces thread invariant remain open.

Checkpoint 133 ([commit](https://github.com/Aphoh/rattle/commit/e32a6174f2cd8ee29fdbdfbe844bf67d44451c39)) replays 116,251 items in both kernels, with no axioms in 842 audited statements. The native fixed-literal induction now connects a finite run of admitted wide literal iterations and end marker to the actual caller return, proving emitted bytes, the preserved prefix, returned reader and upstream coded-block result. Premises include the original loop state, 128 bits ahead at each position, writable output, and the slow-reloop condition. The six native symbol error sites check through typed return. The fast call and caller-return seams are checked separately. The dynamic HCLEN loop proves all 19 ORDER indices and its exact exit under the refill-join premise. The full launch-to-exit refinement and universal thread invariant remain open.

Checkpoint 134 ([b1a85cc](https://github.com/Aphoh/rattle/commit/b1a85cc5c8f7b88a6a8ad6777cb3a2e1c9473e45)) replayed in both AnTT kernels with 116,612 checked items and 852 named audits with no axioms. The fixed literal-run theorem now starts at the successful constructor return, establishes the native loop entry, and checks the reader and emitted bytes through EOB under its literal-run premises. The captured MIR fragment and linked root-table load agree on the direct entry and bit-count update. The actual fast helper also returns More to the same loop with the same reader and output end when either source or output bounds exclude work. The dynamic HCLEN indexed proofs still use an admitted array address. We found that the initializer writes its base 16 bytes earlier, and the native setup proof and route composition are being corrected.

Checkpoint 135 ([ee9679a](https://github.com/Aphoh/rattle/commit/ee9679ae22178c88c84681dab29b74005316676e)) replayed 117,072 items in both kernels, with 863 named audits and no axioms. The successful first fixed-table miss now reaches the native symbols loop with both MIR table encodings and the reader state. The decoder consumes the exact symbols reply and commits either the reader and output end or the Invalid/TooSmall reason. A successful block then branches on the saved final bit. The dynamic initializer at 0x41a388 establishes the corrected HCLEN array address SP+3583, zeros all 19 bytes, and preserves the reader through the real helper calls. The short refill mode separately passed both kernels at that same address. The full dynamic decoder, fixed table release and whole-program proof remain open. The fixed ELF and native Grace results still use the SHA-256 above.

Checkpoint 136 ([cb54510](https://github.com/Aphoh/rattle/commit/cb545106e8faedf468abc601c70126b74b36f0e0)) replayed 117,513 items and 877 named audits in both kernels with no axioms. The complete guarded fast direct-literal iteration checks both guards, the eight source byte loads, bit consumption, byte store, next root entry and the actual backedge. The separate fixed wide literal-run proof carries the header word through the actual constructor, symbols loop and return, then commits the reader and output end and follows the final-bit branch. The corrected dynamic HCLEN initializer now also has a mixed-refill adapter audited in both kernels under the per-state source and reader premises. The final-cache branch reaches the fixed release code when the dynamic cache is empty. The remaining fast paths, release-to-trailer connection and full process/thread exclusion proofs are open.

Checkpoint 137 ([c068725](https://github.com/Aphoh/rattle/commit/c068725224a6229b8293ef1cbdcd6bea45a86268)) replayed 117,674 items and 894 named audits in both kernels with no axioms. The checksum path now accepts the actual coded-block reader. Starting at the final cleanup join, it obtains the checksummed byte boundary by rounding up the final bit position, verifies Adler-32 using the exact output bytes, returns from the decoder, and requests stdout with those bytes under the recorded premises. The optional checker joins wide literals to a short end-of-block refill and native return with the real cursor guards, and independently replayed in both kernels (89,343 items, 21 named audits). The dynamic path now carries all 19 HCLEN values through the physical copies to the real Code::set call, with exact registers and reader. Remaining work includes connecting release to the checksum path, covering all fast/match/dynamic and error routes, and deriving all-execution thread exclusion.

Checkpoint 138 ([0342776](https://github.com/Aphoh/rattle/commit/03427768ef2ba7affc6ad1eb6b56f9aa367a9d61)) replayed 118,004 items in both kernels. The coded trailer now composes through stdout drain, the output/input release contracts, and native exit under the documented host and caller-frame premises. The fixed local table release checks the acquired owner, the free-list stores and the exact decrement, with the actual cleanup edge when the count stays positive and an exact retire call when it reaches zero. The dynamic Code::set path reuses the positive-length setup and copy, and checks its initialized listing state and a generic listing-count step. The full fixed/dynamic decompressor and all-execution thread exclusion remain open.

Checkpoint 139 replays 118,596 items and 931 no-axiom audits in both AnTT kernels. It checks the fixed-table quiet release from linked address `0x41b28c` to the cleanup join at `0x41b74c`, given the local allocator metadata and disjointness premises. It also checks a stored block starting from the actual dispatch branch. That proof preserves earlier output bytes while appending the stored payload. The shared dynamic code-length path now lists all 19 entries and carries the exact symbol ranks to the histogram. The next joins are the concrete short reader refill into the stored dispatch and the quiet release into checksum verification, stdout, and exit. Whole-process coverage and universal no-thread-spawn remain open. [Checkpoint 139](https://github.com/Aphoh/rattle/commit/496b4129b5a98f88b97fde850ef8f806db30ee7a)

Checkpoint 140 replays 118,689 items and 940 no-axiom audits in both AnTT kernels. The concrete mixed fixture’s stored suffix is checked against the codec contract, appends four zeros to the existing output byte and reaches cleanup with a five-byte output slice and exact footer. A separate theorem follows the actual quiet fixed-table release through checksum, normal return, stdout drain, and native process exit under the stated allocator, frame, and host premises. The optional mixed-header replay reaches stored dispatch from the exact first coded-symbol state and preserves reader, output and cache slots. The remaining joins are deriving the exit premises along that same execution and reaching the symbol state from launch. The whole-program no-thread claim remains open. [Checkpoint 140](https://github.com/Aphoh/rattle/commit/414d95e31ec99d554966babc51ab63250f01baaf)

Checkpoint 141 replays 118,968 items and 958 axiom-free audits in both AnTT kernels. The separate mixed-fixture run checks 104,314 items and 41 axiom-free audits in both kernels. It follows one fixed and one stored block from the first native fixed-symbol state through the final Adler-32 check, stdout, and exit. It derives the checksum from the original bytes and takes explicit entry, caller and allocator premises. The integrated replay also connects the first fixed allocation through fallback and the table constructor to the symbol entry, and covers the dynamic code-length histogram. The next targets are proving the mixed entry state from the initial read and decoder setup, deriving all release premises on that same trace, and checking no cross-thread ordering. [Checkpoint 141](https://github.com/Aphoh/rattle/commit/9d82d274cff5c74620d931bc96a8d03a0a286169)

Checkpoint 142 replays 119,213 items and 971 axiom-free audits in both AnTT kernels. The mixed-path thread replay checks 104,598 items and 49 no-axiom audits in both kernels. It exhibits ordinary instructions for the mixed decode segment and requires a singleton registered thread at every split of the checked symbol-to-exit trace. The launch form uses a supplied prefix. The stored-block proof carries the native stack guard, frame pointer, TLS pointer, OS state, allocator and callers from storage dispatch to quiet release and exit. It accounts for all output on success and the written prefix on a stdout error. The dynamic code constructor also checks all 15 cumulative bins. [Checkpoint 142](https://github.com/Aphoh/rattle/commit/e19f3b8a24adc79d0772d3ad41a9fdfa1cc51dcd)

The launch-side development check now reaches the mixed fixture’s 17,544-byte output allocation with the original stdin bytes. The native trace shows that this allocation initializes TLS and that the later warm fixed-table allocation uses another page of the same segment. The cold fixed-table allocation proof does not establish that state. The next link is the actual cold output allocation, warm table allocation, and corresponding release metadata.

Checkpoint 143 passed a clean replay of 119,580 items and 986 axiom-free audits in both AnTT kernels. The mixed regression now has a closed theorem against the original zlib decoder specification. From launch, the modeled stdin reply and EOF preserve all 17 bytes through the native decoder entry and the call requesting 17,544 output bytes, given the recorded placement and stack premises. A separate native proof continues from successful allocation return to the first fixed header and constructor. The exact optional thread replay checked 104,661 items and 52 axiom-free audits. It excludes successful and refused thread creation on every finite continuation of the admitted first-symbol state through the exact footer. The dynamic code constructor now checks its native code-space decision. The open process join is still the actual cold output allocation, the warm table allocation in the shared segment, and their release premises. [Checkpoint 143](https://github.com/Aphoh/rattle/commit/bd05f9d1362c81cf53bc808818cb1657dc57d8ec)

Checkpoint 144, [arm64-codegen](https://github.com/Aphoh/rattle/commit/82c91f55eb8599472e213eb481f9dc17d473f361). Both AnTT kernels passed 119,992 items and 1,009 named axiom-free audits in the integrated replay. The optional mixed thread replay passed 105,730 items and 61 named axiom-free audits. The dynamic sort writes canonical slots through 0x41faa0 on the accepted branch. The warm fixed constructor reaches the first symbol from its allocator certificate. The small-output last-block path checks quiet retirement and return to main from its frame and heap premises. The fixed ELF hash and existing Grace receipts are unchanged. The allocator must still derive the warm certificate, and the proof must derive both main buffer releases and join them to the launched process. The full decompressor and whole-executable thread exclusion remain open.

Checkpoint 145, [arm64-codegen](https://github.com/Aphoh/rattle/commit/4f7768eb3bf8b3cbade53d811600e880c9a9d0d7). Both kernels passed 120,727 items and 1,049 named axiom-free audits in the integrated replay. The optional mixed-thread replay passed 105,767 items and 61 named axiom-free audits. The native dynamic header checks the complete code space and either calls Table::fill with its exact run descriptor or branches to the failure join. The bin-81 cold path reaches the mmap trap. The bin-87 warm path consumes the existing segment queue entry and selects the second page. The mixed footer carries the input-buffer header and cache slot into linked main cleanup, where slot 16 absorbs the exact large release after a separate quiet output release. The initial footer memory and output release still have explicit local allocator premises. The fixed ELF and prior Grace test receipts are unchanged. Whole-program refinement and thread exclusion remain open.

Checkpoint 146, [arm64-codegen](https://github.com/Aphoh/rattle/commit/8a9168e6d77529689cbf0940982b57f92214067c). Both kernels passed 121,359 items and 1,086 named axiom-free audits in the integrated replay. The optional mixed-thread replay passed 105,821 items and 61 named axiom-free audits. The cold medium constructor reaches the first selected page under either aligned mapping success or the successful aligned retry, checks all four headers, and uses the linked bin-81 call frame. The warm bin-87 attach and rt_f36 return reach the refill caller. The selected launch now gives the original input-buffer end header and exact writable bytes at decoder entry. The dynamic wide reader checks the codec lookup given a populated HCLEN root, and the ELF run descriptor bytes have a checked load relation. The first cold block return, native root fill and short reader, final startup-to-cleanup composition, and whole-program thread exclusion remain open. The fixed ELF and its native Grace receipts are unchanged.

Checkpoint 147, [arm64-codegen](https://github.com/Aphoh/rattle/commit/dab5c40b7b7c3c226f15ddea03daf76f9ef5cad7). Both kernels passed 121,839 items and 1,147 named axiom-free audits in the integrated replay. The optional mixed-thread replay passed 106,005 items and 61 named axiom-free audits. The cold page proof reaches its native reset and checks width 20,480, 25 reserved blocks and the initial refill words. The warm page proof derives the refill words, returns its first allocated block and saves the pointer at 0x41de9c. For the selected launch with a budget on the actual main guard and admissible mapping, the decoder frame and placement now follow through the call at 0x416474. The dynamic fill begins from its native variable first-code cursor, and the short refill has checked argument and result boundaries. The cold block return, warm setup and saved decoder-state composition, and whole-program refinement and thread exclusion remain open. The prior Grace tests use the unchanged fixed ELF.

Checkpoint 148 checks the native cold allocator through the bin-81 medium constructor call. The launch proof derives 6,128 bytes of nested stack at the allocator cut from a 12,496-byte guard budget on the reached main state. A zero TLS cache, initial allocator globals and successful admissible mappings remain explicit premises of the cold route. On the warm path, it checks the exact table pointer and owner and joins the constructor to the first fixed literal given the saved decoder frame. The dynamic HCLEN builder now covers all 2,048 native root slots and returns from its four empty long levels. Both AnTT kernels accepted 122,189 items and 1,179 named axiom-free audits, plus 106,143 items and 63 audits in the optional replay. [Checkpoint 148](https://github.com/Aphoh/rattle/commit/733edacaa54013ed278b3695ec9ebbd89d9bc7fd)

Checkpoint 149 checks carry of 70 initial TLS bytes through startup and five initial allocator globals through the first input read. It checks the cold segment owner store at 0x42d1a4, preserves unrelated memory, and carries the native refill words. The warm proof now transports the actual caller frame from queue unlink through the first literal, with guard-register preservation as an explicit endpoint premise. The dynamic HCLEN path connects the linked fill return through repeat and copy to the first wide lookup and its upstream Huffman witness. Both AnTT kernels accepted 122,359 items and 1,186 named axiom-free audits. The optional replay accepted 106,876 items and 65 named axiom-free audits. [Checkpoint 149](https://github.com/Aphoh/rattle/commit/d6b5443a3a98e6ba94217dbb36cf578efde71248)

Checkpoint 150 checks the exact mixed launch through both admissible medium mmap paths, owner and queue publication, bin-81 insertion, frame restoration and return to the actual refill instruction at 0x422588. It keeps the live input bytes, input header and held slot through that prefix. The first-block refill proof now shares the original wide-block native steps with the cold 20,480-byte class. The optional warm path checks guard preservation and connects the actual table pointer through literal, stored block, trailer, stdout and native releases under typed reached cleanup premises. The dynamic cut now validates the first wide HCLEN run and the invalid first repeat-16 branch. Both AnTT kernels accepted 122,933 items and 1,202 named axiom-free audits. Optional replay accepted 107,603 items and 74 named axiom-free audits. [Checkpoint 150](https://github.com/Aphoh/rattle/commit/7ed2f183c3a6f1803470e789d92858efb8faa166)

Checkpoint 151 checks the exact mixed launch through the first output block, TLS arena and destructor installation, linked zero-fill, and success return to the decoder at 0x4189a4. It carries the original input, cache slot and saved frame on the reached path. The optional prefix audit attributes the execution to one registered actor and excludes successful spawn along that witness. The optional warm suffix now starts at the actual queue unlink and checks output, final status and buffer release under typed reached cleanup premises. The dynamic HCLEN loop checks successive wide iterations until completion or the actual short-refill branch and links them to the source codec recurrence. Both pinned kernels accepted 123,924 items and 1,224 named axiom-free audits. The optional replay accepted 108,757 items and 77 named axiom-free audits. [Checkpoint 151](https://github.com/Aphoh/rattle/commit/e4dc253ad54795e60fdb176d236d6743379b48f5)

## Coverage

Keep a list of the named obligations in the end-to-end theorem. Give each obligation one row, including eligible launch, loaded code, ABI, runtime, codec, errors, and thread exclusion. Count a row as complete after the both-kernel replay checks it and the caller proves its premises. Keep the list of audited declarations separately. The declaration count shows replay scope and does not supply a denominator for the end-to-end proof.

The companion checker track is #93.

### Cold allocator metadata and short HCLEN refill

The fixed ELF proof now derives the cold arena, queue and page metadata at the output return. It proves preservation of existing writable addresses and places both successful output mapping routes below the supplied stack reserve. The warm queue entry needs 170,816 writable bytes below the decoder. The separate loader theorem derives this depth from a mapped extent of 177,184 bytes below the initial stack pointer and an admitting runtime guard. Joining the reserve from that exact launch to the warm suffix is the next checkpoint.

The linked short HCLEN refill proof checks 0–7 unread bytes through the padded lookup and symbol-width check. Successful admitted runs rejoin the length loop. Exhaustion reaches 0x41b000 and agrees with the codec failure. The full decompression contract and whole-program thread exclusion remain open.

Both kernels accepted 124,662 items and 1,237 named axiom-free audits in the main replay. The optional mixed and thread replay accepted 108,887 items and 77 named axiom-free audits. Both used ELF SHA-256 `3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866`, the binary from the Grace fixtures. [Checkpoint 152](https://github.com/Aphoh/rattle/commit/212e460f0514d08c93e5d46fe5ee0736258d60e6)

### One launch through warm queue entry

The same Linux launch now supplies the decoder reservation all the way through cold allocation and into the warm queue unlink. Both direct and adjusted mmap choices are checked. The proof derives the mapping order from fresh mappings, backs the nested native table frames, and derives one actor at every split of the reached prefix. The optional proof carries the saved decoder and main ABI words and permissions to the actual pre-copy state at 0x4193e4. Reached return-frame and quiet allocator cleanup evidence remains explicit.

The dynamic reader now checks progress through both wide and short HCLEN length iterations and sends the completed counts and slices to the linked first literal Code::set entry. The medium allocator adds guarded return wrappers for seven sites and ten caller variants. Nine of 74 paired 16-byte return sites have conditional wrappers including the earlier work. The general decompression contract and whole-program thread exclusion remain open.

Both kernels accepted 124,923 items and 1,251 named axiom-free audits in the main replay. The optional mixed and thread replay accepted 110,922 items and 87 named axiom-free audits. Both used ELF SHA-256 `3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866`, also used in the Grace fixtures. [Checkpoint 153](https://github.com/Aphoh/rattle/commit/43d46d27839902e381c868d355f2c4644812ec41)

### Conditional launch-to-exit proof for the mixed fixture

The exact ELF now has a composed Linux process proof from launch through the mixed fixed and stored blocks, trailer, stdout, both buffer releases and exit. The constructed history has one registered actor throughout and agrees with the codec on the expected five bytes. The theorem still requires the reached cleanup evidence and admits the stated launch, allocator placement and stdout premises. The general contract and whole-program thread exclusion remain open.

The loader and process-step proof now supply the exact read-only fixed tables. The dynamic HCLEN proof decides successful or invalid runs for either refill width and transports the original counts and guarded frame through completion. Reachable short-reader backing remains explicit.

Both kernels accepted 124,996 items and 1,260 named axiom-free audits in the main replay. The optional exact import closure checked 110,961 items and 88 named axiom-free audits. Both used ELF SHA-256 `3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866` from the Grace fixtures. [Checkpoint 154](https://github.com/Aphoh/rattle/commit/e9247f1de22e9a843ffd70d026c9a3f14bc6f4a3)













