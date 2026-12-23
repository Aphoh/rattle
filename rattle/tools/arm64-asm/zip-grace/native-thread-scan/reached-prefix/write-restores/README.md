# Two output stubs and the remaining return-word proof

The new result is `ReachedNative.Discharge.linux_on_remaining`. For a `launchOk k64 image l` launch and `OtherRestores (startProcess k64 image l)`, every process prefix satisfies `ZipGraceNativeAttempts.Trace.NoReachedLinuxThreadSvc`. This excludes 220 and 435 in the low 32 bits of X8 at every ready thread's fetched SVC, including refused or unserved calls. `attempts_on_remaining` gives `NoCloneAttempts` and a singleton thread count. This result remains conditional.

## New proofs

The two output stubs in the frozen executable share their six-instruction layout.

| Stub | Paired save | Write SVC | Paired restore | RET |
| --- | --- | --- | --- | --- |
| `__rt_sys_report` | 0x4383c0 | 0x4383cc | 0x4383d0 | 0x4383d4 |
| `__rt_sys_write` | 0x4383d8 | 0x4383e4 | 0x4383e8 | 0x4383ec |

1. `output.patch` strengthens the existing finite branch checks with exclusion of all eight interior addresses from ordinary branch destinations and active BL continuations. RET targets come from those continuations. SVC resumes are handled separately. The graph mask is unchanged.
2. `src/Output.antt` checks exact fetches from the frozen image. From the paired save through the load, the word at SP+8 equals live X30. At either write SVC, X8 is 64. `src/WriteReply.antt` proves that all modeled write replies preserve the word and SP, including the model's treatment of frozen cells. It needs no buffer separation, disposition or success premise. A killed process cannot take a running continuation.
3. `src/OutputStep.antt` gives launch and preservation of the extra invariant for every `ProcStep` conditional on the current return guard. `src/Discharge.antt` uses `ActiveFrame.normal_caller` and `ActiveFrame.load` to obtain the slot. The `Slots.via_frames` induction obtains the current `Slot` before `Slots.advance` and `advance_output` establish the next invariant. The original `Single`, `Tracked` and `Slots` are unchanged. The launch proof consumes no general `ReachedRestores` assumption.

## Remaining condition

`OtherRestores` quantifies over an actual prefix, the preceding `Single` and `Tracked` facts, and a ready actor fetching a successful post-indexed x29/x30 pair from SP with any offset. At all PCs except the two output restore PCs it requires the word at SP+8 to satisfy `Landing`, a checked BL return and normal phase. The preceding `Single` and `Tracked` facts are derived by induction. No new restriction on the set of launches or replies is assumed.

The diagnostic inventory for ELF SHA256 `3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866` lists 76 candidate loads among 38,206 selected words in 49,152 aligned executable words. These two proofs leave 74 candidate addresses in this result. The count is diagnostic. The proof quantifies over all reached qualifying loads regardless of the inventory. The read stub's 0x4383b8 restore still needs evidence that the read destination preserves the word. The earlier fixed traces alone cannot establish this universal property.

## Earlier checks

`low32.patch` adds a range field to `GraceZipWholeSvc.Safe.SafeCode`. The checked MOVZ predecessor gives X8's 16-bit bound. `src/Masks.antt` proves the original and new PC masks agree on every natural address. `Targets.ret_is_active` proves membership and exclusion of listed SVC entry for every reached RET, and can use `Discharge.reduced` as the needed restore law. The included GraphSet source has SHA256 `95de227870bcfe21f8ce288d624b25ebcbcbe6124ce2891b500b84ac5b76b85f`.

The model has external kill, ignored and fatal signal transitions. It has no transition into a user handler. A full Linux correspondence still needs to justify this restriction using launch defaults and the actual rt_sigaction site. It also needs the remaining return-word evidence. 

## Reproduction

The source tree is an input to a fresh private work directory. The two patches apply only to project copies there. Override matching tools as needed with `ANTT`, `EXPORT` and `CORE`.

```sh
work=$(mktemp -d /scratch/output-replay.XXXXXXXX)
bash reproduce.sh /scratch/zip-proof-recovery-98b1e766/source "$work/run"
bash negative.sh "$work/run"
python3 inventory.py /scratch/fixture/decompress "$work/run/GraceZipWholeSvc/src/Mask.antt"
```

The source check imports 940 modules. The exact closure of all 30 named roots has 15,042 items in 554 modules. Both stock kernels passed with native nat, char and string support. Each root reported no axioms. The manifest of exported objects has SHA256 `016850ed9425a792bc9f6055e13691751226bdfaa60298d413577875b3cf8b02`. The negative check changes the claimed MOVZ immediate from 64 to 63 while keeping the frozen ELF intact.


The independent cold replay elaborated all 940 imports from source, then reproduced every statement hash and the complete object manifest. The altered setup was rejected in both `fetch_setup` and `setup_ok`. The inventory was rerun on the frozen ELF and matched the earlier TSV byte for byte.
