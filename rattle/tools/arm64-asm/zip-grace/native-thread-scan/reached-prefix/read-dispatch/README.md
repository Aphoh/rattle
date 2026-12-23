# A conditional stdin and write dispatcher

`CheckedIo.ReadRoutine.calls_does` is an additive sibling of the existing write-only `A64SysRoutine.calls_does`. It returns `DoesAt` for either all operands or the first six. The ARM processor here is `arm64 room` and the shared MIR target is `aarch64_linux`. The operation is independent of the page parameter in the call contract. The native service and image still have to instantiate that contract for the actual mapping budget.

- `CheckedIo.Captured.captured_stdin` in the separate fixture module proves that the inspected main's actual read operands begin with `int u32 (pos 0)`. The generic dispatcher has no zip imports.
- `ReadRoutine.descriptor` combines the low 32 bits from `A64SysArgs.holds_first` with the bound from `slot_low` and `narrow_of "read"`. This produces a genuine 64-bit zero in X0. The service proof `A64SysRead.read_service_at` demands that equality.
- `ReadRoutine.named_read` uses the actual Linux call table, `is_a_transfer` and the register footprint to produce `DoesNamed` from `RequestRead`. `Write.by_named_write` delegates the other branch to the existing write proof.
- The conditional `does_read` branch uses the existing `DoesAt` disjunction. If the register is nonzero, a proof that every reached source read uses stdin contradicts reachability of that precise operation. The zero branch requires a checked runtime request and return. Neither the source reachability check nor the dispatcher makes a native no-thread claim.

## Remaining gates

A concrete caller must prove `OnlyIO` or extend dispatch for each other operation, `ReadsStdin` for all reachable reads and `AsksRead` for the linked read stub. The inspected MIR occurrence is a fixture for the second gate. The linked write and read code, room and host service laws must be provided at their actual addresses.

`Arm64.RtSys.sysWords` currently contains MOVZ 64 and `SysAt.at_svc` states X8 = 64. Moving its address does not produce a read witness. Factor the one variable MOVZ word and syscall number into the common symbolic plan. Keep the original write specialization. Use `ZipReadStub.exact_stub_words`, `prepares_read`, `request_registers`, `returns_read` and `return_registers` to populate the read specialization, adding the PC and write-list equalities of `SysAt`. Reuse `A64SysRun` for frame rights. In the request proof use `A64SysRead.read_service_at` with X0 zero and a transfer comparison on X0 through X2. `RequestRead` includes the actual `OnResult` and `ReturnsValue` continuation. Native step evidence alone does not discharge it.

## Reproduction

```sh
work=$(mktemp -d /scratch/io-check.XXXXXXXX)
bash reproduce.sh /scratch/zip-proof-recovery-98b1e766/source "$work/run"
```

Both stock kernels accepted 5,823 items in 191 modules and all 15 named results reported no axioms. The object-manifest SHA256 is `1a52a5e976b7b035e0fe947a3152fc8e91f0392da24c2131b5859c4613b0ff3b`.
