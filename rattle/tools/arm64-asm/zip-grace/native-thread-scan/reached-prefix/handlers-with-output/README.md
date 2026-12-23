# Frozen Grace handler dispositions with the shared restore premise

This delta targets the published write/report restore and single-actor proofs
at Grace bundle commit `4275c14dba34fcb7538c98da1351803cc67d6558`.
It uses the same frozen `decompress` ELF, SHA-256
`3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866`.
It also uses the already checked handler instruction-window and process
transition proofs through the same published `Discharge.reduced` certificate
as the single-actor result.

- `ReachedNative.HandlerRestores.handler_tables_on_remaining` proves the
  complete table is the admitted launch's inherited table, possibly with only
  SIGPIPE changed to `SIG_IGN`.
- `ReachedNative.HandlerRestores.default_or_ignored_on_remaining` proves that
  every handler entry is either `SIG_DFL` or `SIG_IGN`.
- `ReachedNative.SingleActor.prefix_actor` identifies every modeled thread
  lookup along a prefix as slot zero and thread ID 1.
- `ReachedNative.SingleActor.single_order_and_no_thread_attempt` combines
  the actor conclusion with exclusion of the modeled Linux thread syscalls.

They all assume an admitted launch and `OtherRestores`. For each actually
executed successful link-register restore outside the two checked write/report
stubs, the premise requires that the saved link value satisfy the shared
landing condition, which requires a checked call return in the normal-continuation
control-flow set. It applies to a restore that starts in a ready live thread
and continues running. The proof discharges the write/report restores and
handles modeled changes to the dispositions. Justifying the remaining link
values for the whole frozen program and completing Linux process-model
correspondence remain open.

The merge retains the write/report transfer predicate `forbidden` and its
stronger restriction on ingress to the two output stubs. `SafeCode` additionally
records the checked unique site for syscall 134. The handler proof then uses
its existing local ingress and operand proof. It proves the syscall uses
SIGPIPE and the action at `0x440000`, where the preserved frozen memory
contains `SIG_IGN`.

## Replay

With the pinned AnTT tools from `tools.sha256` on `PATH`:

```sh
./replay.sh /path/to/prepared/grace/source \
  /path/to/native-thread-scan/reached-prefix/write-restores /path/to/new-output
```

Replay checks the original write/report and single-actor package manifests,
reconstructs and verifies their basis in a private directory, applies the two
focused patches, and checks the resulting sources with a fresh module cache.
The stock verifier runs both kernels over the exported closure for the eight
named roots. It compares all statement and object hashes with the receipts.

For stock replay using the companion objects archive, extract into a scratch
directory and pass its `objects` path to `replay-objects.sh`. The script
verifies the manifest before invoking the two stock kernels.

The merged verifier checked 15,448 items in 563 modules with both kernels.
None of the eight roots depend on axioms. The verifier reports 4,757 items
using native evaluation (nat, char, string). The four reused theorem
statement hashes in `prior-statement-hashes.txt` exactly match their
published receipts.
