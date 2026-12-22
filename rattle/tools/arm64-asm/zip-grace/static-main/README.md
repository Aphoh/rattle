# Preserve the frozen Grace static image through startup

This delta applies after the prepared Grace source snapshot based on 221, including the seven-file map/request grant update. It adds proof fields to four startup files and a separate AnTT entry-check project. It needs the frozen-static-placement-replay.tar.gz archive with SHA-256 85d5256367d7562809bf3123076a0ea6db67416924c307f8ee2a0494c481f5f3. The source programs and frozen ELF stay outside this bundle.

## Replay on a cluster CPU

    export ANTT=/scratch/bin/antt
    export ANTT_CORE=/scratch/bin/antt-core
    export ANTT_CLOSURE_EXPORTER=/scratch/zip-proof-recovery-98b1e766/export-closure
    bash replay.sh PREPARED_GRACE_SOURCE FROZEN_STATIC_PLACEMENT_REPLAY_TAR_GZ

The script verifies the four patched source hashes before and after taking a private snapshot. It patches by replacing files in the snapshot. Set ANTT_CACHE_DIR to reuse an existing cache, or leave it unset for a fresh elaboration. When reusing a cache, the replay selects the object files opened by this source check, since old cached dependents may reference the narrower startup records. A small Linux C tracer records those file opens. The slice exporter produces the six named proof roots, and both stock kernels independently check the resulting closure with nat, char, and string enabled. The toolchain uses format 98. The verifier supplies no axiom allowance.

## Statement and coverage

FrozenStaticMain.linked_launch_keeps_initial_statics is stated on the actual output of ZipGraceExit.LinkedLaunch.projects_launch_to_main. Its premises match that proof: valid frozen k64 launch, mapping page size, host stack room below the original stack, and a sysinfo response of the specified width. On the successful branch, the output is the running 0x410dd0 rt_f0 entry with the existing LaunchMainReady evidence. The trap branch supplies no main-entry assertion.

The generic successful-entry fact says each byte of each of the 54 checked compacted static ranges has the same cell as at the ELF launch. It includes the 29 symbol-backed objects, the one-byte logical ledger at 0x480020, the empty heap receiver, and the vacated-static placeholders. The file-backed and BSS transport lemmas connect prior MIR and loader initializers to this preserved cell. No retained object needs a runtime-initialized exception.

The startup globals at [0x460038,0x4600b0) and stack-limit TLS words at [0x47efb0,0x47efe0) sit outside all covered static ranges. The checked write footprint bounds early global stores, and stack_tls_memory specifies the later six TLS words. Stack setup and the syscalls retain their existing trace and argument evidence. The proof changes extend StackLoopReady.gap through the existing stack-growth reply, TLS writes and memory-preserving final call.

## Runtime premises still tracked at call boundaries

- The first scavenge slot at 0x47c7f0 begins as zero and read-write at rt_f0. The path from that entry to the map request must transport those cells and establish ScanFrame's aligned, bounded, 144-byte writable scratch slice.
- RuntimeWords also needs the nonzero cached default at 0x460090, zero writable reservation slots at 0x460098 and 0x4600a0, readable TLS size/alignment words 64 and 8 at 0x460078 and 0x460080, and the readable 0x20000 literal at 0x410bf8. The mutable globals are outside the MIR static layout. Their startup write story and preservation to the particular request are separate from initialized static agreement.
- The existing main TLS byte fact gives [0x47eff0,0x47f036) from the fresh loader. The six stack-limit TLS words require their permission relation and initialized values, using stack_tls_permissions and stack_tls_memory. Reached retries and later allocator calls still need current stack headroom, TLS geometry and ownership, reservation and cache state, and the actual refusal/reply relation.


## Kernel-only replay

The companion frozen-static-main-objects.tgz archive contains the checked closure and its manifest. You can replay it without re-elaborating the sources.

    tar -xzf frozen-static-main-objects.tgz
    (cd objects && sha256sum -c --quiet ../objects.sha256)
    roots=()
    while IFS= read -r name; do roots+=(--show "$name"); done < receipts/ROOTS.txt
    antt-core --kernel both -j 1 --allow-native-ext nat,char,string "${roots[@]}" objects

The packaged receipt comes from the prepared maps snapshot and matches the independently checked object manifest. Both kernels accepted 650 modules and 18,640 items. All six named roots have no axioms.

