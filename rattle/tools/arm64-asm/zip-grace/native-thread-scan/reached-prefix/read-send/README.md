# Preserve a live runtime frame through a send

Apply `send.patch` at `rattle/compiler/backend/refinement/threads`. It changes Calling and Transfers only. The supplied reproduction driver applies it to a private copy and imports the existing consumers and the shared executable theorem.

`HasRequested.sent_memory` exposes the existing on_send projection `held.may_become`. `free_after_send` transports a stack bound. `follows_send_with_memory` returns the very same follow step, both thread-local records with their exact ghost lookups, region equality and the memory transition. A consumer needing the stack projection takes `same_stack_blocks` at each block ID. `follows_send` returns just the step by projection so existing clients can keep their calls. The calling and transfer proofs now infer a common MappingBudget from InsideAt and CoreAt for every phase, including the old 4 KiB specialization.

The 15 named result closures include 8,440 items in 219 modules. Both stock kernels reported no axioms. This verifies the shared theorem and the listed direct consumers. It does not instantiate the full linked x86 or Grace program. The subject program, its native code and its no-clone claim are outside this change.

```sh
work=$(mktemp -d /scratch/send-check.XXXXXXXX)
bash reproduce.sh /scratch/zip-proof-recovery-98b1e766/source "$work/run"
```
