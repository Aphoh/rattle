# Frozen Grace local SIGPIPE window

Replay on a cluster CPU using the prepared Grace source after the startup-handler delta:

    export ANTT=/scratch/bin/antt
    export ANTT_CORE=/scratch/bin/antt-core
    export ANTT_CLOSURE_EXPORTER=/scratch/zip-proof-recovery-98b1e766/export-closure
    bash replay.sh PREPARED_GRACE_SOURCE_WITH_STARTUP_HANDLER_DELTA

ANTT_CACHE_DIR selects an elaboration cache and REPLAY_OUT selects the output directory. The source is read-only. Replay checks the input hashes and verifies all six roots in both stock kernels without any allowed axioms. The receipts directory records the exact closure and both-kernel result.

The local proof takes a running state at 0x4104d4 with intact frozen text and action bytes, and an aligned SP. The exact six-instruction run preserves x30 with no restriction on its value, and reaches the trap at 0x4104ec. The arguments select rt_sigaction for SIGPIPE, action 0x440000, a null old-action pointer, and sigset size 8. The Linux reply exists and is unique. It ignores SIGPIPE, preserves all other dispositions and memory, preserves x30, returns zero, and resumes at 0x4104f0.

The direct-ingress certificate checks all 41,212 aligned words in [0x410000,0x4383f0) with the shared A64 decoder. No direct B, BL, B.cond, CBZ/CBNZ or TBZ/TBNZ targets the aligned interior PCs from 0x4104d8 through 0x4104ec. The live-state corollary uses intact text and a PC in the scanned interval. The six predecessor words of the interior PCs contain neither BL/BLR nor SVC, ruling out creation of an interior continuation via the ordinary next-PC link or syscall-resume convention. Computed branch targets, arbitrary return-register values, signal restoration, execution in mapped padding, and syscall-number closure at other reached sites remain global obligations.

To replay the companion kernel objects without elaborating:

    tar -xzf frozen-local-sigaction-objects.tgz
    (cd objects && sha256sum -c --quiet ../objects.sha256)
    roots=()
    while IFS= read -r root; do roots+=(--show "$root"); done < receipts/ROOTS.txt
    antt-core --kernel both -j 2 --allow-native-ext nat,char,string "${roots[@]}" objects

