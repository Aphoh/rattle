# The read restore and its remaining ownership obligation

The paired read return at 0x4383b8 is conditional across the whole executable. The two write/report sites from the preceding checkpoint still require no destination condition. The concrete first allocation, short-read loop and first successful large growth all supply the read condition on their existing checked paths.

## What the conditional theorem consumes

`ReachedNative.Discharge.linux_on_remaining` takes a legal 64 KiB launch, `OtherRestores`, and `ReachedReadBuffer`. It proves the original `ZipGraceNativeAttempts.Trace.NoReachedLinuxThreadSvc` for every process prefix. `attempts_on_remaining` proves absence of modeled clone-attempt events and a singleton thread count. The code uses the low 32 bits of X8 and the checked MOVZ range. Neither conclusion requires fairness.

- `OtherRestores` requires the saved SP+8 word to satisfy `Landing` on each successful reached x29/x30 paired restore outside 0x4383b8, 0x4383d0 and 0x4383e8.
- `ReachedReadBuffer` is local to a running, waiting actor at 0x4383b4 with syscall 63. Each of the eight addresses SP+8 through SP+15 must be outside the offered [X1, X1+X2) buffer, in modular byte semantics. It requires no equality of post-syscall memory or registers. `ReadBridge.rejects_alias` rules out a positive count starting at the saved word. `empty_ok` admits count zero.
- The `Single` and `Tracked` inputs to these local rules are supplied inductively by `Slots.via_frames`. `Discharge.carry` proves the current slot before advancing the state. There is no general `ReachedRestores` assumption. `Discharge.reduced` supplies this earlier interface.
- The earlier frozen inventory lists 76 candidate loads among 38,206 selected PCs from 49,152 executable words. This result still leaves 74 sites open, comprising 73 general loads and one guarded read site. These counts are diagnostic. The theorem covers all reached qualifying instructions independently of the inventory.
- The relation includes fatal, ignored and kill signal steps. External Linux justification of the handler restriction and a full application-level syscall/environment correspondence are still open.

## Evidence for the read condition

| Checked result | What it establishes | Premises that remain |
| --- | --- | --- |
| `ReadInput.grant_to_read` | The first map grant reaches a protected read. Every modeled reply yields the saved 0x412834 landing and PC 0x4383b8. | Prepared first request and a free grant |
| `ReadRequest.launch_buffer` | Existing chosen process prefix from launch, either a waiting protected read with this universal reply law or the existing startup trap. | Legal launch, system information of the right length, headroom and placement witnesses |
| `ReadRequest.pending_buffer` and `ReadInput.short_read_landing` | Protection and every reply for the short-read loop. | Existing `PendingPrefix`, including the original buffer fact, bounds and the checked call |
| `ReadGrowth.growth_apart` | Full `ReadBufferApart` for the 256 MiB destination at map+64+524288. The grant is disjoint from text and the 1,832 caller and stub stack bytes. | Existing `GrowthInput`, allocator frame and actual `Free` grant |
| `ReadGrowth.growth_read` and `growth_eof` | Protected second request and saved word on every reply. The EOF continuation into decoder entry consumes derived separation. | Existing large-growth entry, runtime/cache and allocator context, placement and for EOF an admissible reply witness |
| `ReadBridge.held_destination` | `MatchesAt.tasks` identifies the transfer, `HoldsBuffers.has_filled` owns the offered bytes and `same_stack_blocks` preserves caller entry geometry. The shared private-stack law rules out overlap and well-formedness rules out wrapping. | Reached matched waiting transfer, call-entry stack geometry, MIR buffer certificate and well-formed poststate |

The read stub's own saved word is below its incoming SP. `InFrame.keeps_callers` applies at or above a callee's top for protected suspended caller bytes. For this stub, `Frame.stack_below_call_is_private` provides the needed ownership fact. The matched bridge identifies X1 and X2 via `A64SysRead.read_call_at` and `read_found`. Linux writability alone would allow an overlapping buffer.

The finite scan excludes branch destinations and BL continuations inside all three stubs. The unchanged graph mask and return-target proofs exclude unexpected RET entry. `ReadMachine.pure_input` checks the save, FP move and MOVZ. `reply_input` uses the existing `ZipGraceReadCall.read_reply_keeps_word` and handles short reads, EOF and errors. The actual loaded read restore is decoded by `fetch_restore`. The saved word is interpreted by `ActiveFrame.normal_caller`.

The missing universal step is to derive `ReachedReadBuffer` for every reached waiting read, including later reallocations and all branch outcomes. One way to do this is to instantiate `held_destination` from the reached compiler/runtime simulation. The path-specific results above cannot establish that universal quantifier on their own.

## Replay

Use a fresh destination on the cluster. The project copies affected siblings and applies three small patches in its private work directory. It leaves the supplied source tree and frozen ELF unchanged. The previous write-only proof remains a separate checkpoint.

```sh
work=$(mktemp -d /scratch/read-restore.XXXXXXXX)
bash reproduce.sh /scratch/zip-proof-recovery-98b1e766/source "$work/run"
bash negative.sh "$work/run"
python3 inventory.py /scratch/fixture/decompress "$work/run/GraceZipWholeSvc/src/Mask.antt"
```

The frozen ELF SHA256 is `3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866`. The source limit of 500 million steps allows the imported arithmetic example to elaborate. The exact exporter selects the transitive closure of 55 roots. Both stock kernels checked 21,671 items in 765 modules, with native nat, char and string enabled. Every root reported no axioms. The complete object-manifest SHA256 is `5002935fc54d35720e308bceb5f1c29a454d15af7abe71689156b8c4e5967143`. The negative test changes the claimed read MOVZ from 63 to 64 with the ELF unchanged and requires the frozen setup fetch to fail.


An independent replay first elaborated 1,237 imports from a cold cache and verified 51 roots. It extended that cache by 42 imports for the large-growth proof, then reproduced the entire 55-root object manifest and all 55 statement hashes. The reproduction script checks the complete suite directly.

The full compressed stock transcript can be regenerated by the replay.
Its archived hash is recorded in `optional.sha256`. The reduced transcript
includes every statement hash and its axiom audit.
