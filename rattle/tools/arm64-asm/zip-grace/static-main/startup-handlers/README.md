# Frozen Grace handlers at the startup checkpoint

This delta applies to the prepared frozen source after the first map-refusal delta. It strengthens the already checked startup and process-launch proofs, with no new launch premise and no new execution path.

## Replay

    export ANTT=/scratch/bin/antt
    export ANTT_CORE=/scratch/bin/antt-core
    export ANTT_CLOSURE_EXPORTER=/scratch/zip-proof-recovery-98b1e766/export-closure
    bash replay.sh PREPARED_GRACE_SOURCE_WITH_FIRST_REFUSAL_DELTA

Run on a cluster CPU. ANTT_CACHE_DIR can point to an existing elaboration cache. REPLAY_OUT selects an output directory. The script checks the source hashes, patches a private snapshot, and replays six named roots in both stock AnTT kernels. The receipts directory contains the source digests, named roots, verifier result, and proof-object manifest. The kernel checker permits the nat, char and string extensions and no axioms.

For kernel-only replay from this directory, extract frozen-start-handlers-objects.tgz and check its manifest.

    tar -xzf frozen-start-handlers-objects.tgz
    (cd objects && sha256sum -c --quiet ../objects.sha256)
    roots=()
    while IFS= read -r root; do roots+=(--show "$root"); done < receipts/ROOTS.txt
    antt-core --kernel both -j 2 --allow-native-ext nat,char,string "${roots[@]}" objects

## Exact checkpoint

FrozenStartupHandlers.linked_launch_handlers_at_main is stated on the successful output of ZipGraceExit.LinkedLaunch.projects_launch_to_main. It retains valid launch, k64 page geometry, host stack-room placement, and the expected sysinfo reply width. The successful output is the original 0x410dd0 rt_f0 entry. Its handler table is exactly Load.initHandlers l.ignored with entry SIGPIPE set to SIG_IGN. The proof gives pointwise preservation for every other signal, and every entry is SIG_DFL or SIG_IGN. Register x30 points to 0x410034 and the three checked exit words there are the original _start return target. The startup trap branch carries its existing outcome.

The checked PipeTrap at 0x4104ec has syscall number 134, signal 13, action pointer 0x440000, a null old-action pointer, and sigset size 8. The read-only action supplies SIG_IGN. unique_pipe_answer establishes the exact successful reply, and PipeInstalled.old_handlers gives the update used in the checkpoint theorem. The exit words at 0x410034 mask x0 to its returned status to eight bits and execute exit_group at 0x41003c.

## Remaining later-execution obligations

To extend the result beyond rt_f0, prove a reached-call closure for the frozen program and runtime. Establish that every reached signal-disposition change has the permitted effect. In particular, exclude a later call or return into __rt_ignore_pipes at 0x4104d4 or its trap at 0x4104ec, or verify the same SIGPIPE-ignore operands on any revisit. Rule out a computed rt_sigaction number at any other reached svc, and carry the disposition invariant through the admitted host steps. Then the existing signal-delivery model can rule out invoking a caught handler using the resulting handler-table invariant.

The optional fixture diagnostic in receipts/fixture-opcodes.log disassembles the pinned ELF. It finds one direct immediate assignment of 134 to x8/w8 in the linear .text decode, at 0x4104e8 before the trap. The dynamic obligations above require control-flow and register-value evidence.

