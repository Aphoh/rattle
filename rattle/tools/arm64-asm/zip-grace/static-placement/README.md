# Frozen Grace static initialization

The three AnTT projects use the captured pre-optimization MIR projection and the existing checked vacating, machine memory, and ARM64 Linux loader definitions.

## Replay

On a cluster CPU, unpack the bundle into a writable directory. Pass the Grace source tree after its existing preparation step has populated the checked source, generated MIR projection, build mounts, and frozen ELF quote. The path must contain the sibling directories rattle and elf-raw.

    export ANTT=/scratch/bin/antt
    export ANTT_CORE=/scratch/bin/antt-core
    export ANTT_CLOSURE_EXPORTER=/scratch/zip-proof-recovery-98b1e766/export-closure
    bash replay.sh /scratch/zip-proof-recovery-98b1e766/source

Set ANTT_CACHE_DIR to reuse an existing elaboration cache. Set REPLAY_OUT to put logs and exported objects elsewhere. The script reads the prepared source tree and writes its outputs beside this bundle by default. The stock checker runs both kernels with the nat, char and string extensions and no axiom allowance. The exporter and checkers must use the format-98 toolchain. The receipts directory records the exact proof-object closure manifests and both-kernel results from the packaged run. Each new replay emits its own manifests.

## Checked results and premises

- FrozenStaticPlacement.compacted_initial_memory proves that shared MIR initial_memory gives initialized memory. compacted_static_layouts verifies the addresses, sizes and writable flags of all 54 ordered blocks. The 31 retained definitions comprise 29 positive-size symbol matches, a one-byte ledger at a candidate address and a zero-sized receiver. The 23 vacated entries use an 8192-byte block at 0x481000 and 22 empty ranges at 0x483000.
- FrozenStaticZeroInit establishes writable zero cells throughout [0x460038,0x480010) under a valid k64 launch. Eleven agreement roots check actual MIR memory and loader bytes for all 117,217 bytes of the 11 retained .bss objects.
- FrozenStaticFileInit checks every byte of the 18 file-backed objects using actual MIR byte lookup and the frozen AnTT image quote. It connects the matching bytes pointwise to the loader under launchOk k64, with read-only permissions for 17 .rodata objects and read-write permissions for one .data object. Its ledger_agrees root checks the actual one-byte MIR initializer and the read-write zero in the mapped tail at 0x480020. The empty immutable receiver is aligned to one at 0x4403b4 and has an empty byte interval.

The ledger is alloc::LEDGER, captured as Mir15.item1258. The allocator is a heap::Heap receiver, captured as Mir6.item604. Both lack ELF symbols. In the six MIR LEDGER uses, static_pointer feeds address_of and the resulting local goes unused. The four Heap MIR wrappers pass the address as receiver argument zero, which is unused in the concrete callees. The diagnostic scan reproduces this evidence. A checked pass proving the address computations irrelevant to native execution, or function refinement proving the required relation directly, remains open. The k64 facts need startup preservation before they can be used as MIR main entry facts.

## Optional independent ELF and MIR diagnostic

    python3 audit.py PREPARED_GRACE_SOURCE /scratch/fixture/decompress > audit.tsv

The Python diagnostic uses readelf and SHA-256 on the actual file, independently decodes the captured MIR initializer expressions, compares ELF symbols and PT_LOAD bytes and permissions, and scans the concrete MIR pointer uses. It writes initializer-inventory.tsv and placements.tsv. The inventory classifies all 31 retained entries and gives half-open byte intervals. The AnTT checks use the separately pinned GraceZipElf.Raw quote. The ELF SHA-256 is 3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866.

