# Lean-zip on Grace proof coverage

The integrated replay uses the original lean-zip ELF with SHA-256
3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866.
The full process theorem remains open. [Tracking issue](https://github.com/Aphoh/rattle/issues/94)

| Obligation | Checked in this checkpoint | Remaining |
| --- | --- | --- |
| Original MIR projection | Four lookups for each of 657 selected names, plus main and all 54 statics through pruning and vacating. Safety, whole releases and the source contract follow for that program. | Discharge the remaining optimizer rows and connect the resulting behavior to linked execution. [Source replay](source-verdict/projection/compacted/) |
| Optimization | Fourteen of the 80 changed function rows selected from the original 635. Both kernels accept the exact original contract through the optimizer under the 66 remaining row premises. | Certify each pending row in the exact program, including its intermediate inlining. [Sealed optimizer replay](source-verdict/projection/optimized/sweep-if-due-sealed/) [Exact output rows](source-verdict/projection/optimized/sweep-if-due-source/) |
| Static layout and initialization | All 54 ordered MIR blocks. The 31 retained blocks include 29 matched native symbols and two logical placements. The proof checks all 11 BSS objects and all 18 bytes of file-backed initializers and preserves all 54 ranges through successful startup to the linked main entry. | Maintain the relation during application execution. Establish the reachable native uses for the logical placements. [Static inventory](static-placement/) [Main-entry replay](static-main/) |
| Runtime calls | Nine frozen symbol bindings. Entered unmap and remap are checked under their ABI and kernel premises. Map includes the entered request and grant and the actual first ENOMEM path to a null return. Both cleanup slots and service sites have a shared page-width contract and checked native bindings. All 85 cache words and their permissions are checked at the reached first scavenge entry. Under its stack guard the actual sweep returns to 0x414a28, cleanup executes, and the second mmap request is reached. Two modeled ENOMEM replies reach the exact SIGTRAP branch or the earlier startup trap. A free grant after the first refusal returns the exact granted base through the real retry wrapper. | Complete the allocator return to its MIR caller, later reentry paths, and the original MIR behavior after resource refusal. [Integrated replay](replay.log) [First refusal](static-main/first-refusal/) [Scavenge entry](static-main/first-scavenge/) [Complete empty-cache sweep](static-main/full-sweep/) [Second map request](static-main/map-retry/) [Two refused maps](static-main/two-map-refusals/) [Second map grant](static-main/retry-grant/) [Cleanup contract](map-cleanup/) [Reached slots](reached-slots/) |
| Decoder heap across the first dynamic header | The linked wide refill preserves the TLS pointer and full medium allocation witness. Checked interval placement supplies that witness from the warm heap. The first dynamic miss reuses the existing native stream step. | Establish placement and heap evidence at every reached miss from the initial decoder entry. Cover the short refill and loop reentry. [Header transport](decoder-header-transport/) [Allocator placement](decoder-allocator-entry/) |
| Changed native output | Both rebuilt variants replayed with the existing function proofs. Table::new changes its frame and scratch register. Bits::fill_last changes registers in two condition sequences that govern a linked copy call. | Replay the same caller and heap proof on x86, Grace, and changed Grace output. [Rebuild and replay](perturbed-rebuild/) |
| Single-threaded execution | The integrated proof excludes attempts within simulated prefixes. The independent decoder scan checks every aligned word in all three executable pages and binds the scan to native fetch. A 38,206-address candidate set contains the entry and excludes the spawn stub and every BR and BLR. The whole-prefix native theorem now excludes both Linux thread-creation numbers using the low 32 bits of x8, under the explicit reached saved-word premise. The graph matches the previous native mask at every address. | Prove that every reached successful paired restore reads a valid saved continuation. The audit reports 76 candidate restore sites. Two output stub restores have whole-prefix certificates. Of the 74 open sites, 73 need saved-word evidence and the read stub needs a matched caller on every reached waiting visit. The shared caller and buffer proofs then establish separation. The first grant, short-read loop and first 256 MiB growth supply it on their checked paths. [Read restore replay](native-thread-scan/reached-prefix/read-restores/) [Matched read proof](native-thread-scan/reached-prefix/read-entry/) [Write and report restore replay](native-thread-scan/reached-prefix/write-restores/) [Control graph](native-thread-scan/control/) [Native prefix replay and premise](native-thread-scan/reached-prefix/) [Thread proof inventory](NATIVE-ATTEMPTS.md) |
| Grace fixtures | Eighteen independent valid, corrupt and boundary cases ran on the frozen bytes. | Preserve the exact ELF through final proof replay. [Grace receipt](fixture/grace-fast-prefix-recheck.log) |

Successful startup preserves every inherited signal disposition except SIGPIPE,
which becomes ignored. The original exit continuation at 0x410034 is in x30
at main entry. The six-instruction local window gives the same SIGPIPE-ignore action
for any caller, with checked direct, call-return and syscall-resume ingress
constraints. For every modeled prefix including terminal endpoints, the
handler table equals the inherited one with at most SIGPIPE changed to
ignored. The merged theorem uses the same 74-site saved-word premise
as the write/report and single-actor proofs.
[Merged handler replay](native-thread-scan/reached-prefix/handlers-with-output/)
[Whole-prefix handlers](native-thread-scan/reached-prefix/handlers/)
[Startup handlers](static-main/startup-handlers/)
[Sigaction window](static-main/startup-handlers/window/)

The reached syscall proof also localizes number 134 to the specific
SIGPIPE setup trap. The existing restore premise covers that result.
The frame adapter transfers caller protection from the shared compiler
proof to the native stack word, and checks that the first map refusal
preserves suspended caller words. It leaves local save-to-restore
protection for the active frame as a separate obligation.
[Sigaction site](native-thread-scan/reached-prefix/sigaction/)
[Shared frame replay](static-main/frames/)

The two restores on the first reached map-refusal path read the checked
continuations at both actual LDP instructions. The native prefix proof
also identifies the only modeled actor as thread index 0 with tid 1
under the remaining saved-word premises.
[First refusal restore states](static-main/refusal-restores/)
[Single-actor replay](native-thread-scan/reached-prefix/write-restores/single-actor/)

The compiler models x86-64 and AArch64 Linux with the same LP64
little-endian source convention. The host page width is separate and
enters through the shared mapping budget.

The shared send theorem retains the stack-block ownership witness across
the waiting transfer, for any mapping width. Its existing caller theorem
projects the same reached outcome. The native read proof consumes that
witness and checks the actual 16-byte frame push and continuation reload.
Coverage of every reached read still needs the native call match.
[Shared send transport](native-thread-scan/reached-prefix/read-send/)

The restore at 0x410640 is checked on both startup probe paths. A visit
outside the checked probe continuation still needs caller evidence. The
valid return target set by itself permits this address.
[Startup restore](native-thread-scan/reached-prefix/startup-restore/)

The conditional ARM dispatcher selects stdin reads and writes using
the shared Linux call table and the exact descriptor operand. It
requires the linked native read request and return witness and source
coverage for the selected rows. [Read and write dispatch](native-thread-scan/reached-prefix/read-dispatch/)

The linked ARM read and write wrappers share the selected instruction,
argument, stack and return proof. The frozen quotation matches the
original ELF. Both kernels check all twelve instruction words and the
read result for short reads, full reads, EOF and errno under the
matched-caller premises. Whole-program call coverage and other system
rows remain open. [Linked read and write](native-thread-scan/reached-prefix/linked-io/)

The x86 Linux send transition reaches the same state as the published
shared send-memory theorem. Both kernels replay that statement with
the same shared proof hash. One verified x86 Cat build has matching ELF bytes, both-kernel source
verdict and hardware behavior at its held read. Direct kernel composition
still needs the per-ELF linked source and reached caller witnesses.
[Shared proof at the linked x86 interface](native-thread-scan/reached-prefix/x86-send/)

[Verified x86 Cat, same ELF across all three receipts](native-thread-scan/reached-prefix/x86-verified-cat/)
