# Frozen Grace first map refusal

This delta uses the prepared Grace map/request snapshot after applying the static-main and refusal-entry deltas. The refusal-entry source replay reports the path to that prepared source tree. The two strengthened contexts expose the write-footprint facts already established by the native main prologue, first allocator null path, and null-keep proofs. The added proof uses those facts with existing map setup and refusal proofs.

## Replay

    export ANTT=/scratch/bin/antt
    export ANTT_CORE=/scratch/bin/antt-core
    export ANTT_CLOSURE_EXPORTER=/scratch/zip-proof-recovery-98b1e766/export-closure
    bash replay.sh PREPARED_GRACE_SOURCE_WITH_REFUSAL_ENTRY_DELTA

Run on a cluster CPU. Set ANTT_CACHE_DIR to reuse an existing cache or REPLAY_OUT to select an output directory. The replay checks the precise input-file digests, patches a private copy, checks the resulting proof source, then exports and checks the exact closure in both stock kernels. All six named roots are in receipts/ROOTS.txt. No axiom allowance is supplied.

For kernel-only replay, extract the companion archive in a directory that has this source bundle's receipts directory:

    tar -xzf frozen-first-refusal-objects.tgz
    (cd objects && sha256sum -c --quiet ../objects.sha256)
    roots=()
    while IFS= read -r root; do roots+=(--show "$root"); done < receipts/ROOTS.txt
    antt-core --kernel both -j 2 --allow-native-ext nat,char,string "${roots[@]}" objects

## Checked result

On the map path of the existing LinkedLaunch launch prefix, every cell below 0x4600b0 is preserved from the actual rt_f0 entry through the map trap. The kernel ENOMEM transition preserves those cells. The RuntimeWords record at the trap and at the concrete refusal reply therefore supplies:

- Both zero, readable and writable reservation slots at 0x460098 and 0x4600a0
- The readable, nonzero cached default at 0x460090
- The readable TLS size and alignment words 64 and 8 at 0x460078 and 0x460080
- The readable 0x20000 reserve literal at 0x410bf8

The original launch stack gap, exact map trap stack pointer, and preserved stack permissions establish the required aligned 64-byte writable RefusalFrame. The theorem launch_first_refusal_returns_null_or_traps reuses Room.first_refusal_returns_null and composes its ProcSteps with the admitted linked launch prefix. Its successful case contains the actual map trap state and a RoomReturn witness identifying the null result and helper-return PC. Its other case preserves the startup trap.

The result retains the linked prefix's valid-launch, page geometry, host stack-room placement, sysinfo reply width, and MapHeadroom premises. It selects the modeled ENOMEM reply and leaves the map-grant path to its existing proof. The checked null-return path may write the reservation slots. Callers must establish current reservation and cache state before a later retry. The shared process matching after the first reply and the scavenge continuation are outside this proof.

