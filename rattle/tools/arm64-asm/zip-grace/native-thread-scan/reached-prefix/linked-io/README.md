# Frozen stdin and write refinement

This private delta applies to the recovered 98b1e766 source. The fixed Grace ELF has SHA256 `3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866`. The proof consumes its checked `GraceZipElf.Raw` byte quotation. Equality of the quotation to the external file and Linux launch correspondence are separate obligations.

## Reproduce

Run on the cluster with an unused target path and the recovered source root.

```sh
work=$(mktemp -d /scratch/linked-io.XXXXXXXX)
bash reproduce.sh /scratch/zip-proof-recovery-98b1e766/source "$work/run"
```

`io.patch` is relative to `rattle/tools/arm64-asm/proofs`. The earlier `send.patch` is relative to `rattle/compiler/backend/refinement/threads`. The script applies each to private copies. It mounts the original qualified `ZipGraceChecksumBlock.FrozenRuntimeSymbols` unchanged and exports dependencies of the named roots. The exporter only selects objects. Stock `antt-core --kernel both` checks the whole selected closure with native nat, char and string. No axiom allowance is used. A cold replay elaborated 907 imported modules and both kernels checked 14,742 items across 658 objects. All 61 roots report no axioms. The statement and object hashes match. The script separately rejects a forged positive result on the modified MOVZ after checking the original.

## Scope and obligations

- `RtSys.IoAt` is indexed by a single instruction and X8 selector. Legacy `SysAt` converts by `writing_at`. The original write statement hashes listed in `legacy-statements` and both shared send hashes remain unchanged. Generic `A64SysDoes.asks_io` checks the ABI frame, selected service, scratch preservation, and the full `OnResult` / `ReturnsValue` continuation for every fitting i64 answer. This includes the restored x29 and return through x30. The old write wrappers specialize to their original 4 KiB interface.
- `CheckedIo.Frozen` resolves read and write at 0x4383a8 and 0x4383d8. It checks all 12 words and the SVC bytes from the frozen ELF. `wrong_movz` replaces only bytes at 0x4383b0 and 0x4383b1 so MOVZ X8,#63 becomes MOVZ X8,#64. Both kernels prove mismatched read and matched write on the mutated image.
- `CheckedIo.Linked.request_read` gives `RequestRead` from the real linked bytes, `IsCalled` and fd 0. `request_write` gives `NamedWriteAt`. Both use the same `MappingBudget` and overflow policy as the enclosing build. `calls_at` supplies the system-call branch of `DoesAt` for full and first-six operand dispatch. It needs the image extension, ordinary stack/image disjointness, host services and resume law, ARM target, Linux table and at least 16 bytes of room in each routine. Stack separation then follows from `IsCalled`. It needs `ReadsStdin` for all reached source reads and `OnlyIO` for all other names. The captured stdin operand is one occurrence. The report operation in core::panicking::abort_at requires a separate proof or a reachability exclusion. The rest of the program and runtime are outside this claim.
- `CheckedIo.Linux.linux_return` specializes the reached kernel transition using the X8 equality selected by `A64SysRun.svc_regs`. It covers all modeled Linux read replies, including bounded short or full reads, EOF and negative errno. It preserves the mapped set. It requires `FollowsSourceAt`, a reached matching in-call task carrying that X8 value, host correspondence and an actual `LinuxSvc` transition. The shared `Transfers.follows_send_with_memory` remains a separately checked common proof of the send step. These outputs do not by themselves prove reached-call coverage, stack provenance for every visit, the launch theorem, or raw native thread exclusion.
