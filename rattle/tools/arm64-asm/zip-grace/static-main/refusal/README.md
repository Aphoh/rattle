# Frozen Grace runtime refusal words at main entry

This delta extends the startup proof after the static-main delta with SHA-256 70b5eb6faeff0a173d03e9faaacae44fd582e1cc4bede71aa2b662e341e08084. It applies to the prepared map/request snapshot based on 221. The delta contains proof source and configuration changes.

## Replay

    export ANTT=/scratch/bin/antt
    export ANTT_CORE=/scratch/bin/antt-core
    export ANTT_CLOSURE_EXPORTER=/scratch/zip-proof-recovery-98b1e766/export-closure
    bash replay.sh PREPARED_GRACE_SOURCE FROZEN_STATIC_MAIN_DELTA_TGZ

Run on a cluster CPU. Set ANTT_CACHE_DIR to reuse an elaboration cache, and set REPLAY_OUT to move replay artifacts. The script makes a private source snapshot, applies the prior static-main source delta, verifies this delta's exact inputs, then applies the new patch. It exports precisely the opened cache objects, excluding declaration interfaces, and checks the five named roots with both stock kernels and no allowed axioms. The receipts directory contains the patched-input digests, named roots, verifier results, and exact closure manifest.

For kernel-only replay, extract the companion frozen-refusal-main-objects.tgz and verify its manifest.

    tar -xzf frozen-refusal-main-objects.tgz
    (cd objects && sha256sum -c --quiet ../objects.sha256)
    roots=()
    while IFS= read -r name; do roots+=(--show "$name"); done < receipts/ROOTS.txt
    antt-core --kernel both -j 2 --allow-native-ext nat,char,string "${roots[@]}" objects

## Checked statement

FrozenRefusalMain.linked_launch_initial_refusal_words lifts the shared RuntimeWords record and a nonzero cached default to the actual successful 0x410dd0 rt_f0 output of projects_launch_to_main. The existing launch validity, mapping page size, host stack-room placement, and sysinfo reply-width premises are unchanged. The trap branch has no user-main assertion.

- The fresh ELF loader maps the runtime-global window writable and zero-filled. The checked startup write history avoids both 8-byte reservation slots, at 0x460098 and 0x4600a0. Both start as zero and remain zero, readable, and writable at rt_f0.
- The checked TLS startup stores write 64 at 0x460078 and 8 at 0x460080. The actual last-store facts and memory transport establish the values and readability at rt_f0.
- The checked startup history records the selected default at 0x460090. It is either the launch soft stack limit or the constant 0x800000. A valid launch gives a positive soft stack limit, so the cached word is nonzero in either case.
- The frozen read-only text literal at 0x410bf8 is 0x20000 and remains readable at rt_f0.

The two reservation slots can change after allocator stores. To use these facts for first refusal, transport them to the first map trap and through the actual refusal reply, and separately establish the scavenge scratch-stack frame. Later calls need call-site invariants for current reservation words, cache contents, writable scratch stack, TLS state, and the kernel reply.

