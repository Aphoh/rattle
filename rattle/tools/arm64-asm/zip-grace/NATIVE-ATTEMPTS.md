# Thread services and native Linux attempts

The reusable admission proof is in `ZipGraceNativeAttempts.{Numbers,Admission,Trace}`. It works with arbitrary page size and mapping budget. The fixed launch in `Result` uses the captured whole MIR, the pinned ELF and `k64`. `Safety` identifies the shared-machine premises this proof uses.

| Checked unit | Coverage | Evidence |
|---|---|---|
| ARM64 raw thread syscall numbers | 2/2, clone 220 and clone3 435 | `Numbers.thread_number_served` reduces both numbers through the actual page-aware classifier. A served clone asks for `starts_thread`. The classifier has no service for clone3. |
| Native process-step event constructors | 23/23 constructors in this pinned `ProcStep` | `Trace.step_no_attempt` handles both `p_clone` and `p_clone_refused` before considering the reply. |
| Spawn-event variants | 2/2, `ev_spawn` and `ev_spawn_refused` | `Trace.trace_no_attempts` handles every finite prefix from a source that satisfies `NoReachedThreadSvc`. |

The event list alone cannot exclude an unmodelled syscall. At each matched, running, ready SVC, a missing service would allow the shared machine to begin an ordinary instruction. Instruction safety rules that out for the fetched SVC. A service for either number would let the shared machine enter `starts_thread` immediately. The complete optimizer-unit proof excludes this before success or refusal. The resulting `Result.grace_excludes_thread_svc` rules out raw requests as well as unmodelled clone3. `Result.grace_no_clone_attempts` derives the finite event assertion.

## Raw requests along a constructed trace

`ZipGraceProcessStartup.RawRequests.offered_syscall` reads the actual
syscall number for each process step that issues a request, including
the unmodelled-syscall constructor. If the reached endpoint excludes
the unmodelled-syscall fault, no earlier step on that trace can have
taken that constructor. `modelled_trace_excludes_raw_thread_requests`
then turns the existing no-spawn-events proof into a certificate for
the raw numbers 220 and 435 along the same trace. Syscall replies are
separate steps and do not issue a new syscall.

The optional mixed fixture applies this rule to the actual checked
trace and its alternate startup trap. The immediate-EOF proof applies
it from the reached anonymous input mmap request to process exit. These proofs retain the
respective fixture premises and cover the constructed traces.

The raw encoding scan covers all 49,152 aligned words of the
page-rounded executable mapping. Every word matching the SVC opcode
mask is exactly the encoding with immediate zero.
`GraceZipWholeSvc.Classify.all_svc_words_use_zero_immediate` checks
this without relying on the model's SVC classifier.

## Open acceptance test

For every accepted launch of the pinned ELF, derive a single shared initial state, host and convention, configuration, and mapping budget with both properties below, then instantiate the theorem on arbitrary `ProcSteps`. Check the resulting theorem with both kernels and no axiom whitelist. Its premises must no longer mention source safety, matching, thread numbers, return slots or trace purity.

1. Establish `SafetyFacts` on reachable live shared tasks for the actual linked source, including instruction safety and service necessity. `FollowsSourceAt` suffices via `safety_projections`. Snapshot and fair-run obligations are unused.
2. Establish `CoversThreadCuts` for all reached ready thread-number SVCs. Prefer the stronger, number-independent supplier `CoversSyscalls`. The existing launch `ExplainsAt` and one-step `StepSimAt` suffice by `Trace.simulated_syscalls` and `Trace.cover_thread_cuts`. Supplying these universally for the real program remains open.

The selected mixed traces, return guard, and producer replay provide evidence for their stated premises. The remaining whole-executable work includes the general simulation, memory-ordering obligations, and decompression.

## Audits

The project is under `proofs/zip-native-attempt-check`. The first
focused receipt checks ten named roots in both kernels. The safety
receipt checks those roots and the three additional safety results.
[Native-number audit](fixture/native-thread-number-replay.log) ·
[Safety audit](fixture/native-thread-safety-replay.log)
