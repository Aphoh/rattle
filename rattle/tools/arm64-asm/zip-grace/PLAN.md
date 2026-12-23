# Proving lean-zip on Grace

**This plan is closed.** It proved one frozen ELF at fixed addresses, and that work does not carry over to another program. The [shared backend proof](../../../compiler/backend/arm64/README.md) replaces it. The files here stay as a record.

Prove the existing decompression contract for the frozen AArch64 ELF
`3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866`
on Grace with 64 KiB Linux pages. Use the original MIR and the existing
codec, runtime and process proofs.

1. **Replay a shared caller and heap proof.** Expose the x86 build's per-ELF
   evidence at the existing `IsLinkedAt` boundary. Start with Cat's reached
   read. Check AArch64 frame, stack and call data against the actual MIR
   and ELF and feed it to the same shared proof. Replay one caller and
   heap theorem for the same source on x86, Grace, and a Grace rebuild
   with changed registers or stack slots. Cover a grant, refusal, and
   cleanup from reached states. Reject a changed saved continuation or a
   write that overlaps its saved stack word.
2. **Compose the frozen ELF with the original contract.** Check the real
   optimizer witnesses against original and post-pass MIR. Apply the
   shared checker to reached startup, heap, calls, I/O and decoder loop
   states. Compose those effects with the existing source proof for
   every modeled prefix and fair non-killed run. Connect native resource
   refusal to the existing source overflow rule and allocation ledger.
3. **Close thread exclusion and replay.** Derive valid saved continuations
   from the reached frame proof. Rule out all native `clone` and `clone3`
   attempts, including refused attempts, and show the proof needs no
   ordering between threads. Replay both stock AnTT kernels without
   holes or extra axioms. Run independent valid, corrupt, and boundary
   fixtures on the same bytes and publish the hashes and repro steps.

The first milestone is the current focus. Use fixed paths as regression
cases and add a case when it demonstrates a missing reusable proof rule.
The shared proof handles source calls, ownership and process behavior.
Target adapters handle instruction effects, the ABI, ELF loading and
Linux page width.

[Coverage and receipts](COVERAGE.md) ·
[Original checkpoint log](history/issue-94.md) ·
[Checker issue](https://github.com/Aphoh/rattle/issues/93) ·
[Fixed ELF issue](https://github.com/Aphoh/rattle/issues/94)
