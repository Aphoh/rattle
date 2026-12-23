# Exact Grace optimizer certificate for the resize wrapper

The structural matcher scanned the 73 open rows following the Table constructor checkpoint. It found one exact match for specializing a call, moving the sole fall-through switch arm into the shared tail, and joining its final copy assignment. The checked row is `0xbe2b65b7b0893bc1`, linked symbol `rt_f10`, captured name `alloc::vec::buffer::resize_or_abort#860bcf57ce3e7fa5`. Its original source function is `0xf41d6e15cf0cffc5`. The call goes through the existing picked descriptor for instance `0x564c54fd1385e9f3`.

The checker verifies the exact recorded optimized function. The scope starts from `compacted` and uses the same `picked` map as the previous rows. The source body has nine MIR statements counting inside the switch arms, and the recorded post body has eight. The checker follows the same cold abort call in the failure arm. In the negative test, deleting that call caused the control-hoist proof and its dependents to be rejected.

| Replay | Kernel items | Named axiom-free audits | Covered scope |
| --- | ---: | ---: | --- |
| Slice | 8,582 | 5 | Exact row, 72 pending, and `AreDerived` with those 72 row premises |
| Source transport | 20,643 | 6 | Slice plus conditional source transport for safety, whole mappings, `ShowingAt`, and `AllowsAt` |

Eight of the 80 changed rows in the linked MIR slice now have exact certificates. The source-transport theorem `ZipResizeWrapper.through_resize_slice` takes the 72 outstanding derivations, runtime and mapping parameters, and the existing `SourceRefinement` premise. The proofs use the native nat, char and string extensions. Both AnTT kernels accepted the named roots. The earlier Table selection theorem retains its statement hash. The facts here concern the captured MIR and source transport.

## Replay commands

Use stock Linux x86-64 AnTT tools, Python and GNU shell tools. Tool identities are recorded in `reference/tools.sha256`. Run on cluster CPUs with a fresh output directory. A stock replay needs `ANTT_CORE` or `antt-core` on PATH. The source replay additionally needs `ANTT` and `EXPORT_CLOSURE` or the corresponding commands on PATH.

The source replay is included here. The optional archives for stock-only
replay are in the original portable bundle, with SHA-256
90e10854f33d3e582a86170c7551837a289a76c3d447479913ec1eea4061d534.
On the cluster it is available under
/scratch/grace-opt-open.7NlV0nwT/resize-wrapper-8of80-portable.tgz.
Place the matching slice-closure.tgz or full-closure.tgz beside replay.sh
before using stock mode.

    bash replay.sh stock slice /scratch/fresh-resize-slice
    bash replay.sh stock full /scratch/fresh-resize-full
    bash replay.sh source slice /scratch/fresh-resize-source /path/to/prepared/source
    bash replay.sh source full /scratch/fresh-resize-transport /path/to/prepared/source

The source modes regenerate the base and four-row extension from the recorded inventories, verify the expected quotes, generate the resize proof and compare it with the checked source. Full mode applies the three-file optimizer transport patch in a disposable copy, or verifies that it is already present. The slice mode uses a private copy of the Table source projected through the previous `slice_derived` theorem. The receipt checker verifies the named statements and the digest of the sorted unique dependency hash lines. Raw logs may vary with the worker schedule.

## Next candidates

The structural inventory in `receipts/structural.tsv` covers all 73 inputs. The next five by combined original and final statement count involve distinct residual rules. A positive test for each must prove the recorded post lookup with the same compacted program and instance map.

- `030190cd36dfe381` (`rt_f71`, 14 + 23) needs expansion of the two removed helper calls, including the TLS-dependent path, and placement of the surviving `rt_f31` call under the new guard. Check both newly emitted branch outcomes.
- `cbf8c1f96859ff98` (`rt_f42`, 5 + 38) has separately checked inlining through the exact optimized `7441d5b1732a6845` leaf. Inline `50e3ec98995aded8`, move the loop guard, and check exact body equality after propagation and renumbering.
- `5109202a825b3ef6` (`rt_f1`, 28 + 19) has no direct calls to inline. Compose the loaded thread-local first-field access, propagate the nine operand assignments and remove the redundant outer block while preserving the loop exit and indirect callee.
- `2be22112e34902c2` (`rt_f53`, 12 + 37) needs the three removed allocator calls expanded with exact atomic operations and three checked `with_addr` operand rewrites.
- `46e00326a372a08c` (`rt_f35`, 20 + 33) needs the two replaced helpers and the new jump into the block that contains `heap::lent::hand_back`, including the bypass path.
