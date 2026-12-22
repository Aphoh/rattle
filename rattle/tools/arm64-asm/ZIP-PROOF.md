# Prove the lean-zip decompressor on Grace

The target is the unmodified `examples/zlib:decompress` program with the
`lean-zip` codec. The program reads one complete stream on standard input.
It writes the decoded bytes and returns 0 for a valid stream. It writes no
bytes and returns 2 for an invalid stream. The existing contract also covers
I/O errors. Resource limits and host behavior remain subject to the Rattle
model. See the [program contract](../../examples/zlib/decompress/src/main.rt).

## Pinned inputs

| Input | Revision or hash |
|---|---|
| ARM64 compiler and runtime from [PR 27](https://github.com/Aphoh/rattle/pull/27) | `b3806850475bd52761ae1f4e90bbd15cf5a31f4a` |
| Model and refinement from [PR 30](https://github.com/Aphoh/rattle/pull/30) | `f644f3109dd059de8dd965918546791756263133` |
| Exact ELF, SHA-256 | `3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866` |
| Serialized decompressor `decompress.rtb`, SHA-256 | `e5134a9ed15d751552c4af5ebaadb96bffbae17c3f5ed0ee1d9d1a0a7ec2ba7e` |
| Captured MIR `decompress.mir.gz`, SHA-256 | `08b95392a26a450f40f5c6f2f34880722a06570ad5d06d1a69766240ecd708b2` |
| Target | AArch64 Linux on NVIDIA Grace with 64 KiB pages |

If a runtime change changes the ELF, record a new hash. Recheck the
byte-specific proofs and rerun the native tests on the new file.

## Checklist

1. **Freeze the fixture.** Build from the pinned source. Record the ELF, MIR
   bodies, optimized MIR, and function addresses. Run valid, corrupt, and
   boundary inputs on Grace. This step is complete for the hash above.
2. **Prove the loader.** Connect the ELF parser to the exact loaded text.
   Check TLS, zero-filled memory, and the entry point. Include 64 KiB launch
   conditions. The replay bundle covers these checks in the model.
3. **Prove runtime startup at 64 KiB.** Adapt the existing `hello` proof.
   Use the actual stack bounds, TLS, and input pointers for this executable.
   From each launch accepted by the 64 KiB model, both kernels checked a
   path through `prlimit64`, the stack-default store, and the return to
   `_start`. The same path now covers the argument and environment walk
   and records the relocated stack-top store. It then enters
   `__rt_arguments` and writes the original `argv` and `envp` pointers
   to the linked slots. Both argument-count paths continue through the
   environment walk and publish the auxiliary-vector pointer before entering
   `__rt_find_tls` at `0x410258`. The launch path continues through the
   auxiliary vector, program-header lookup, and main thread-pointer write.
   It returns to `_start` at `0x410028` with `TPIDR_EL0 = 0x47eff0`.
   The same launch path then reaches the stack probe loop at `0x4105dc`
   after the second `prlimit64`, `sysinfo`, and the size and address clamps.
   It preserves the saved return words and the gap below the launch stack.
   An exact launch has a matching initial
   shared-machine state, including its memory rights. The page-aware
   `mmap`, `munmap`, and `mremap` simulations are checked against the same
   model as stdin, given the host classification and ownership premises.
   The 64 KiB stack-probe step has separate native and shared-model checks.
   The native path now returns to `_start` at `0x41002c` after successful
   growth, with SP, x29, and x30 restored and the six TLS writes accounted for.
   The growth proof exposes the stack comparison, lowest mapping address,
   and soft-limit checks. The 64 KiB model also allows the full eight-byte
   read across adjacent pages when the post-growth memory permits it.
   The composed launch path installs `SIG_IGN` for SIGPIPE from the linked
   read-only action record and enters `__rt_main` at `0x410dd0` with the
   original SP, thread pointer, and installed stack register. A separate
   checked path takes a modeled `EFAULT` response and retries with half
   the request capped at 8 MiB. Seven refusals reach the `BRK` size
   threshold under the stated stack bounds. From any accepted launch and
   modeled `sysinfo` reply, the checked policy selects a relational path
   to `__rt_main` or `BRK` with at most seven refusals. The executable
   runner has a matching trace through its first admitted growth probe
   using its modeled `sysinfo` bytes and explicit stack headroom.
   Runner correspondence for retries and per-step ownership remain open.
   The Linux process proof begins at `startProcess`, preserves the
   sanitized launch signal mask, records the SIGPIPE installation,
   and reaches `__rt_main` or the linked `SIGTRAP`. The shared process
   proof follows the same ELF launch to the first allocator syscall and
   derives its frame, text, and register premises from that path. At
   the linked `svc #0` at `0x410b50`, it matches either a successful
   anonymous mapping at any admitted free address or a modeled `ENOMEM`
   reply to the shared process. The theorem takes the existing launch
   conditions, 64 KiB mapping geometry, stack headroom, modeled
   `sysinfo` bytes, and a caller-supplied choice of admitted reply.
   The stack-overflow alternative still reaches the linked `SIGTRAP`.
   Given stack
   headroom, the successful path continues through the first allocator's
   empty-cache scan and return, completes the null `heap::alloc::kept::keep`
   path, and reaches the exact first `mmap` instruction. The captured
   MIR's pending request and the linked runtime's raw and rounded
   lengths each specify 1 MiB, or sixteen Grace pages.
   For a modeled free mapping at `0x600000`, the native allocator and
   captured MIR return the same payload pointer and write both mapping
   header words. The composed native path initializes the input vector
   and blocks on the first read into that payload. The proof takes the
   saved frame and intact text at the mapping request as premises.
   Separate checks cover the successful native return and vector setup
   for every admitted free mapping and the source header stores for a
   symbolic aligned base and live provenance.
   The native launch proof now derives the saved frame and intact text
   at that request from the actual startup path. From any admitted free
   mapping it reaches the blocking read into a writable 512 KiB buffer.
   The paired proof derives occupancy of the linked allocator data page
   and uses it to match every admitted mapping to the full successful
   MIR return, with the same pointer and a live 512 KiB source payload.
   Under explicit empty-cache, stack, and TLS premises, a first
   `ENOMEM` runs the cleanup and makes a second 1 MiB request. The
   trace covers a second refusal. Its wrapper cleanup remains to be
   connected to the out-of-memory trap.
   The executable runner theorem covers the first scan iteration.
4. **Connect stdin and stdout.** Add `read` requests and replies to the
   ARM Linux model. Connect them to the shared Rattle I/O trace. Cover
   short reads, EOF, errors, and calls that wait. Reuse the existing
   `write` refinement. Both kernels checked the shared stdin request and
   reply simulation and the resulting Linux-to-MIR theorem. The linked
   read site in `__rt_main` now has an entry-to-request proof and a
   reply-to-return proof. The latter covers short reads, EOF, and failure
   when the output buffer excludes the saved frame and the reply state has
   a writable stack and intact text. The argument proof reads the actual
   vector descriptor and used length, checks the strict subtraction, and
   follows the address-1 branch for a zero count. The MIR proofs check the
   count, pointer rebase, and typed read request at their captured locals.
   The process proof records the actual blocking request and the response,
   then follows the linked continuation to the error branch or EOF, or
   returns to the loop header with the used length incremented by the
   positive byte count. It identifies the bytes written by the kernel
   and proves that they survive the caller's continuation when its
   writes are disjoint from the read buffer.

   The shared launch proof now reaches the first blocking read at
   `0x4383b4` after an admitted first allocation. The same native
   steps establish the input vector, the 512 KiB writable buffer, and
   the request on descriptor zero. The linked read returns to the
   shared proof as a waiting process with its read request recorded.
   A first allocation refusal or launch stack trap remains a separate
   outcome of this theorem. For immediate EOF, using the modeled Linux
   read table, the shared proof now consumes the zero-byte reply and
   follows the linked branch into the decoder with an empty slice.
   The common read reply adapter takes permission for each byte
   actually written. EOF supplies that premise because it writes no
   bytes. The first allocation also establishes shared ownership
   of the complete input buffer. The native instruction and blocking
   request simulations preserve that ownership. Under an admitted
   successful first mapping and the Linux read table, the first reply
   theorem covers any modeled data, EOF, or error reply and the linked
   main continuation. The proof recovers the actual bytes in the
   reached input buffer on success and the kernel error code on failure.
   The shared input-loop proof handles a sequence of positive replies
   totaling at most 256 KiB, followed by EOF. It reuses the native
   loop invariant for the used length, rebased pointer and prefix
   bytes. Each reply and the next blocking request preserve ownership
   of the initial buffer. The resulting matched execution enters the
   decoder with the accumulated input bytes. This result takes an
   admitted first allocation and the modeled reply sequence. Larger
   input needs the shared growth, copy and cleanup cases.
   With a backed decoder stack at that entry, the matched path
   advances to the first zeroed allocation call. It checks the
   linked call target, computes the size from the actual accumulated
   length, and passes alignment one. The shared sizing lemmas check
   the same saturating arithmetic as the captured MIR. With a
   6,368-byte guard budget at the reached main entry, the proof derives
   decoder frame backing from the original stack and preserves it
   through the input allocation and the read loop. The free input
   mapping also keeps the received bytes outside the decoder frame,
   so the new call preserves those bytes. The decoder allocator's
   reply and continuation remain separate obligations.
   A separate checked empty-input path follows the zero-size
   allocation return and the decoder's short-header rejection without
   reading an input byte. It verifies the same rejection in the
   existing zlib contract. This path uses a backed allocator frame
   and reaches the linked decoder error dispatch before cleanup.
   The composed return then stores the native `None` tag in the actual
   main-frame result slot and restores the decoder's saved registers.
   The proof recovers the result address and saved registers from the
   captured prologue and the allocator's unchanged caller frame. It
   assumes the backing for the live caller and allocator stack intervals.
   From the returned `None` tag, a separate proof checks the rejection
   branch in main and the release call for the original 524,288-byte
   input buffer. When the checked large-buffer release absorbs the
   buffer into the allocator cache, that proof follows main to
   `exit_group(2)` with stdout unchanged. The launch proof still needs
   to establish the release's metadata and cache premises and connect
   this last segment to the reached state.
   [Empty decoder and rejection replay](zip-grace/fixture/grace-empty-return-replay.log)

   With the 7,328-byte stack allowance and an admitted first mapping,
   the fixed ELF now reaches the returned `None` in main from the
   loader on an immediate EOF. The proof also projects this path into
   the shared process model and derives the two frame permissions from
   the original stack. The allocator lemma independently checks that
   this buffer's recorded extent selects cache slot 16 and that a zero
   in that slot suffices for insertion without displacing a mapping.
   Release still needs the reached control words, cache permissions,
   and original input metadata.
   [Immediate-EOF launch replay](zip-grace/fixture/grace-empty-launch-replay.log)

   The immediate-EOF launch proof now preserves the actual input
   pointer, capacity, mapping header and main's saved return address
   through the decoder. The fresh mapping stays disjoint from the
   backed native decoder and return slots. The two release call frames
   come from that same stack reserve. A separate shared refinement
   follows the absorbed-input cleanup and `exit_group(2)` with
   stdout unchanged, using the existing shared exit service.
   On immediate EOF, the fixed ELF now reaches `exit_group(2)` from
   the loader when startup reaches main with the 7,328-byte stack
   allowance and the first input mapping is admitted. This theorem
   also projects the execution into the shared process model. It
   recovers main's saved frame pointer from the native mmap and read
   calls, proves the allocator control words and all 85 cache slots
   are accessible, and establishes that slot 16 absorbs the original
   buffer using the native mapping header. Release and exit preserve
   the OS state from the decoder's return to main. The startup trap
   remains a separate possible outcome. The theorem handles the
   modeled zero-byte read, and the general decoder and whole-program
   thread-exclusion obligations remain open.
   [Immediate-EOF status-2 proof replay](zip-grace/replay.log)
   The first-read theorem derives that disjointness from the admitted
   free mapping and the checked caller frame, and continues through
   the error, EOF, and positive-count branches.
   It derives the descriptor for an immediate EOF and enters the
   decoder with an empty slice. A first reply of 1 through 262,144
   bytes preserves the descriptor and reaches a second blocking read
   with the rebased pointer and remaining capacity. EOF on that read
   enters the decoder with the accumulated length. The native stdout
   proof checks the linked syscall request, offered bytes, and return
   with SIGPIPE ignored. The write loop and the decoder-to-output
   handoff remain open.
   The optimized source main now requests the same first read as the
   native process and updates its accumulated length on a positive
   reply. The source trace states its memory replies explicitly.
   On a full first read, the linked program computes the growth size.
   The linked trace starts at the full-vector loop, follows the
   zeroed allocator through an admitted 64 KiB-page mapping, copies
   the initialized 512 KiB prefix, and inserts the old pointer into
   slot 16. The second blocking read retains the original bytes.
   EOF on that read reaches the decoder with the replacement
   address and accumulated length. This trace assumes the caller
   frame and runtime facts at the loop entry. A composed launch trace
   preserves the caller's allocation context across the first read
   and checks that all 512 KiB of received input are present at
   decoder entry. Its premises include the initial stack and mapping
   conditions, the allocation context at the blocked first read, a
   full first reply, an admitted growth mapping, and EOF on the
   second read.
   The source machine replays the release and next read at two
   concrete pairs of mapping addresses. For any admitted disjoint
   placements, the relocated source effects and native second read
   agree on the buffer address, count, and initialized bytes.
   At the observed grown address, the source EOF trace and native
   decoder call agree on the input address, length, and bytes.
   From a blocking read's zero-length reply and a valid caller-frame
   descriptor, the process checks the linked EOF branch, builds the
   input slice and enters `decompress::decode` with the accumulated
   length, result slot and return address. The captured MIR constructs
   and passes a slice with the matching pointer and length. Establishing
   the descriptor and ownership throughout the read loop remains open.
   Given the descriptor, the loop-header proof checks the remaining
   capacity against the 256 KiB growth threshold and reaches the
   blocking read when the available space meets that threshold.
   On that path, any sequence of positive short replies totaling at
   most 256 KiB, followed by EOF, passes the accumulated bytes to the
   decoder under the caller-frame and buffer premises.
   The decoder prologue checks its 3,968-byte frame guard and saves
   the input address and length, result address, and actual link.
   The linked sizing code computes the same saturating products, sum,
   and minimum as the captured MIR. A checked size guard selects the
   zeroed allocator or the out-of-memory routine. The zeroed allocator
   receives the computed size and alignment one. The out-of-memory
   routine reaches the linked trap and the modeled Linux SIGTRAP.
   For the 524,288-byte input path, the launch trace continues through
   the decoder's first successful allocation. It checks the cache scan,
   the admitted mapping on a 64 KiB-page kernel, and the return to the
   decoder with the requested buffer, exact mapping metadata and
   zeroed payload. It takes the decoder frame, cache state and mapping
   availability as premises at that call.
   At the observed mapping address, the captured decoder MIR also
   returns from its first allocation with the same metadata and zeroed
   extent and preserves the input block. The native allocator preserves
   occupied caller bytes outside its stack and cache writes and proves
   that the new mapping excludes those bytes.
   From launch through the selected read and allocation path, the linked
   decoder saves its input arguments, preserves the received bytes and
   copies 65,531 bytes, resets the bit reservoir, and copies a further
   32,773. At the second `__rt_copy` return to `0x4196ac`, the 98,304-byte
   output prefix equals the two slices of the received input list. The
   proof takes the header windows from that list and derives the input
   buffer's write permissions from the earlier read and growth path.
   It still assumes the documented stack, placement, and runtime
   conditions. The allocator proves that its new mapping excludes the
   occupied input and caller frame. At the observed heap placements the
   captured source MIR reaches the checksum with all nine stored blocks
   copied. It checks the exact input and output cursors, the final-block
   branch, and preservation of earlier output. The first source bulk
   store also has a byte-for-byte comparison with the linked native copy
   on the same received input. The native backedge advances arbitrary
   admitted stored-block cursors and branches on the final bit. A separate
   native path covers final-block cleanup up to trailer handling.
   For an arbitrary input cursor with at least eight bytes left, the
   native refill proof checks the fast branch for eight available bytes,
   reads all eight bytes from the supplied input buffer, and assembles
   them in little-endian order. For any initial count below 64, the
   linked stores preserve the absolute bit position and satisfy the
   codec's existing `Buffered` invariant with at least 56 counted bits.
   The proof reuses the upstream `num-loaded` and `buffer-load` lemmas.
   It assumes the correspondence between those eight memory bytes and
   the input list, the incoming bit-reader invariant, and the stack and
   permission premises. For zero to seven remaining bytes, the linked
   branch builds the three-word reader on the stack and calls `rt_f14`
   with the captured source, input limit, and return buffer. Given a
   writable caller and callee frame, the proof checks the helper's
   stack-limit branch, callee saves, input reader copy, and the linked
   call and return that zeroes all eight scratch bytes. Both the fast
   path and the helper's entry through scratch zeroing have Linux
   process traces with a single thread and no possible syscall.
   Copying the remaining input and returning the new reader are open.
   The fast refill continues through the three-bit block header and
   the exact native dispatch to stored, fixed Huffman, dynamic Huffman,
   or reserved-block handling. The reserved branch checks the error
   flag and zero result length at the decoder error join. With four
   input bytes available, the stored branch aligns the cursor, reads
   both little-endian length fields from the input, and takes the
   success or malformed-length continuation according to their sum.
   Separate proofs check the general input and output capacity tests
   and the linked copy dispatch for zero and positive lengths. For a
   positive length, the linked copy and existing decoder backedge agree
   on the bytes written and the updated reader and output cursors,
   with admitted permissions, disjoint stack and output, and the
   caller's block-ending flag. The positive-length path from the accepted
   length pair includes the input and output capacity checks. For a
   positive final stored block with no allocated Huffman tables, the
   proof continues from copy setup through the native trailer entry
   and preserves every copied byte. The empty stored path reuses the
   same native backedge and reaches the trailer if the block is final
   and the Huffman table slots are empty. The positive-length copy
   agrees with the existing codec's stored-block parser given the
   admitted input byte representation, length fields, and stack and
   mapping premises. The parser lemmas also cover a short header, a
   mismatched complement and a truncated payload. One native theorem now
   connects the admitted eight-byte refill through the block type,
   aligned length pair, payload capacity checks, positive-length copy
   and decoder backedge. Both empty and positive lengths take their
   linked routes. The positive-length route agrees with the codec
   parser and, for a nonfinal stored block, re-establishes the native
   refill state and preserves the input byte list. These results
   retain the incoming buffer, placement, bounds and phase premises.
   Discharging those premises for arbitrary sequences of blocks and
   checking Huffman decoding remain open. The fixed-Huffman branch,
   when its tables are absent, now has a linked proof through the first
   table constructor and nested empty-table builder. It checks the two
   stack guards and proves that all five scratch arrays used by
   `Code::new` are zeroed by the linked repeat routine. Each fill
   preserves the arrays initialized before it. The replay re-quotes
   the actual optimized `Table::new` MIR, executes its initial five
   assignments in the Rattle denotation, and proves that every byte
   of those locals agrees with the corresponding native stack bytes.
   The native packing proof follows the linked copy calls and inline
   stores into the 1,552-byte stack `Code`. It checks the five packed
   arrays against the same MIR locals and the zero symbols field.
   The proofs take writable stack space and stack-limit bounds as
   premises. A separate native theorem checks the first `Entry`
   seed and all 2,048 repeated entries in the root table, plus the
   288 subtables of 16 entries each. The combined native theorem preserves
   the stack `Code` object. Separate proofs check all three copies
   that assemble the outer `Table` on the stack. The native return
   theorem checks a 28,176-byte copy into the caller's result slot,
   preservation of the root and subtable bytes, and restoration of
   the frame and return address at both call sites. It starts with
   initialized arrays. The composed native proof starts at the
   actual function entry and accounts for the saved words and result
   pointer through the return. It takes the caller's argument and
   mapped writable stack as premises. The MIR proof executes the
   complete captured function and checks the concrete layout against
   the compiler report from an assembly-identical build. An encoding
   theorem relates every defined byte of the 28,176-byte native result
   to the complete MIR result and allows arbitrary bytes in padding.
   Both fixed-Huffman calls follow from the parent constructor's stack
   frames and lift to a single-threaded process path with no syscalls.
   The second call preserves the first result. A separate checked
   continuation preserves both result relations as it copies the
   tables into the caller's paired stack object, assuming writable
   stack space for both copies. The next native path reads the allocator
   cache pointer through TLS. It preserves the staged tables on both
   branches. The empty-cache branch checks the stack guard and reaches
   the call that initializes a thread-local arena, with the requested
   56,352-byte size and 8-byte alignment accounted for. The local arena
   entry checks its stack guard and swaps zero into the global spare
   arena slot, reading its previous pointer. The dispatch reuses a
   nonzero pointer or enters the linked mapping helper with a 2,104-byte
   request. The Linux model rounds that request to one 64 KiB page
   and checks both a successful fresh mapping and an ENOMEM reply in
   the singleton process. The successful path now follows the native
   mapping helper back to the arena caller, selects the mapped pointer,
   and executes the first ID claim from the linked compare-and-swap
   loop. This composed singleton path starts at the local arena entry,
   assuming an empty spare slot, ID word one, the admitted fresh mapping,
   and writable stack and allocator slots. A separate loader theorem
   checks the initial spare and ID words for every admitted launch.
   For the populated TLS cache route, the linked
   sizing loop computes an exponent of 5 and a size class of 87 for the
   table pair and loads the corresponding page pointer at cache offset
   728. Separate local arena proofs reuse the native repeat and copy
   theorems to check four zero-filled arrays, the initial room counters,
   and five stack copies used to build the allocator object. They also
   preserve the pending arena pointer in x24. The successful initialization
   body brings those fills and copies together with the inlined scalar
   stores, copies all 2,104 bytes from the assembled stack object to
   the selected arena, and restores the caller's stack and saved
   registers through the native return to `rt_f29`. It assumes the
   caller's saved frame and a writable, disjoint target. The composed
   singleton proof now discharges those body premises from the real
   prologue and the modeled fresh mapping. It covers successful local
   arena creation from its call entry to its return in `rt_f29`, with
   the table bin at offset 728 initially empty. It assumes an empty
   spare slot, the initial ID word, an admitted fresh nonzero mapping,
   and stack room. A further native theorem checks the fallback sizing
   path and its choice of bin 87 for the 56,352-byte table pair.
   The composed singleton path preserves the caller's size and
   alignment, reads the initially empty bin, and reaches the actual
   page allocator call with the arena pointer and bin 87. Its
   guarded prologue selects the large-bin case. A further proof follows
   the linked page allocator from its real entry through draining the
   empty delayed list, calling the bin 87 search, and returning from that
   search with a null page at `0x4223f8`. It assumes a writable, guarded
   768-byte stack, a disjoint writable arena, and the three empty words
   used by this path. It preserves the arena pointer, bin, stack limit,
   and the pending-page flag on the way to the sweep. The next proof
   follows the linked sweep call and checks all 97 empty-bin iterations.
   Under the fresh arena counter and empty spare-page premises it
   increments the gain and sweep counters, resets the interval to eight,
   and returns to the allocator at `0x422534`. The next linked call
   enters the page constructor at `0x425c44` with the arena, bin 87,
   and the pending-page flag. From that entry, a separate theorem
   follows the first medium-page path through the empty spare slot
   to the actual `mmap` syscall at `0x410b50`. Its request is
   `0x1ffff0` bytes, which maps 2 MiB with 64 KiB pages. The proof
   assumes guarded stack space, the stated fresh arena fields, and
   a writable empty medium spare slot. It checks the modeled successful
   reply for an admitted placement and the ENOMEM reply. The arena
   and medium-segment paths share the proof of the successful return
   from the mmap wrapper. For a positive first placement, the linked
   segment mapper computes its remainder modulo 2 MiB. The aligned
   path keeps the mapping. For a misaligned first placement, the
   composed process proof reaches the linked unmap wrapper with the
   original address and the `0x1ffff0`-byte request. The next process
   theorem checks the linked `munmap` and preserves the alignment remainder
   in the stack word outside the unmapped range. It follows the actual retry
   to `0x410b50`, where the requested length is `0x1ffff0` plus that
   remainder. On Grace an admitted first base is 64 KiB aligned, so Linux
   rounds this request to 2 MiB plus the remainder. The retry proof takes
   explicit stack, alignment, extent, and disjointness premises. The modeled
   retry accepts an admitted fresh placement or reports ENOMEM. Successful
   placement also checks the linked return to `0x42d464`.
   From the aligned branch at `0x42d510`, the linked mapper installs
   the original mapping address at offset 56, its requested length
   at offset 4,224, and flag 1 at offset 4,232. It restores the saved
   registers and returns the segment pointer to `rt_f54` at `0x42cd60`.
   The composed process proof now follows the observed Grace retry
   branch from the page constructor at `0x425c44` all the way back
   to `rt_f54` at `0x42cd60`. It derives the saved caller words from
   the linked prologue and preserves them through both mappings and
   the intervening unmap. It assumes the stated fresh arena and
   guarded stack, an admitted positive misaligned first placement,
   and an admitted 2 MiB-aligned retry placement above the executable.
   The page model supplies the writable segment and disjoint stack
   for installation. The retained native trace had first base
   `0xe041abca0000`, retry length `0x29fff0`, and aligned retry base
   `0xe041abc00000`. The linked `rt_f54` continuation separately
   checks the nonnull return, writes the page shift, stride, count,
   and two zero queue words, then reads the flag and enters the first
   of four page header iterations at `0x42ce30`. The process proof
   now derives its saved shift, page dimensions, readable flag,
   writable header, and disjoint spill from the constructor and
   admitted placements. It covers the full caller frame across the
   mappings and the unmap. It reaches the first iteration with
   index zero, four pages, and flag one. A separate native loop
   proof checks the five field writes in all four page headers.
   It checks the first payload offset of 4,608 and the next
   offsets at 512 KiB intervals, advances the index to four, and
   reaches the loop exit at `0x42cef8`. The composed process proof
   supplies the loop's memory permissions and live-register values
   from the checked runtime prefix. It now derives the outer saved
   registers from the linked prologue, preserves their stack words
   through the mappings and page writes, and restores them at the
   linked return to `rt_f36` at `0x4261a8` with the initialized
   segment pointer in `x0`. The two medium runtime functions share
   one checked epilogue proof. The linked process proof carries
   the restored arena, size class and bin into `rt_f55` at
   `0x42cf24`. It also checks that the first page's `in_use` flag
   is still zero at the call. The composed proof derives the
   callee's guarded writable frame, readable disjoint flag, and
   zero segment use count from the checked caller, mappings and
   header writes. It follows that flag to the first free-page
   selection at `0x42cf94`, checks the two ownership flags become
   one, and checks the segment use count becomes one at
   `0x42cff4`. For a retry mapping below the active stack, the
   composed process then checks the page-to-segment address mask,
   reloads the initialized shift of 19, and derives and spills the
   512 KiB page stride by `0x42d054`. The arithmetic model proves
   that the initialized first-page offset and size class give nine
   blocks. The linked process reads the initialized start pointer,
   subtracts the segment base, and computes the usable span of
   519,680 bytes in `x0` at `0x42d0b8`. It derives the
   first page's writable header, block size, and bin from the
   original constructor and checks every linked `page::init`
   store through `0x42d178`. Those stores clear the initial
   queues and flags, set block size 57,344 and bin 87, and store
   nine in the reserved-block field. For the admitted arena above
   the initial spare slot and below the active stack, the process
   proof preserves the arena ID through allocation and page
   initialization. It checks the real `STLR` at `0x42d1a0`
   stores that ID in the aligned segment-owner word. This proof
   uses the single CPU instruction semantics for the release
   store. Next it preserves the used/page-count words (one and
   four), checks the classification branches, increments the
   four-page unfilled counter, and selects the unfilled queue
   path at `0x42d2b8`. The composed proof derives the initially
   empty queue head from the arena, then checks the two segment
   links and the queue head store through `0x42d334`. The
   attachment epilogue is checked separately with its explicit
   saved-register and stack premises. The composed process
   proceeds through the `was_free` flag and second linked
   `STLR`, at `0x42d36c`. It derives the owner ID and writes
   that ID to the page owner word using the same checked
   single-CPU release rule as the segment owner. Given an initially
   empty class-87 page bin, the process also installs the first
   page in that bin, preserves the actual saved frame, and returns
   the initialized page pointer in `x0` to `rt_f36` at
   `0x426204`. The same trace preserves the constructor's saved
   words from its prologue, through both mappings and both nested
   calls. With the short-refill call's actual link in `x30`, it
   checks the constructor's stack-slot round trip and return to
   `rt_f30` at `0x422588`, with the initialized page in `x0`,
   the original stack pointer, and `x19` through `x27` and `x29`
   restored. A separate caller theorem starts at that return PC,
   checks the nonnull page and empty free-list branches, and follows
   the native geometry loads, division and remainder to the choice
   of one initial block at `0x422948`. It then checks the capacity
   update, null next-pointer write and free-list insertion. It pops
   that same block, clears the head, advances the used count to one,
   and places the payload address in `x0` at the real epilogue entry
   `0x422a9c`. A composed process theorem now derives the linked
   page fields and writable payload from the real constructor and its
   admitted mmap replies. It carries the allocator's writable spill
   frame across the calls and mapping steps. Starting with the guarded
   constructor stack, the initially empty class-87 bin, and the caller's
   writable spill frame, it supplies `second + 4608` in `x0`, with a
   single live block on the initialized page. The composed allocator
   theorem starts at `rt_f30` entry `0x4221a0`. It checks the guarded
   prologue, initial empty-bin search and sweep, constructor call, and
   the full admitted retry and refill through the return to `rt_f29`
   at `0x421eb4`. It derives the saved slots from the actual prologue
   and restores the original SP and `x19`–`x27` and `x29`. The result
   points to a writable 57,344-byte block. The proof requires the
   guarded 960-byte stack range, the initialized empty arena, and the
   stated mmap outcomes. Other allocator outcomes, whole-process
   thread exclusion, and Huffman composition remain open.
   A further composed trace begins at the first local-arena constructor.
   It obtains the arena words, guard, 64 KiB page mode and allocator
   arguments through the native arena mmap and the actual fallback
   call. It composes that call with the allocator theorem and the
   fallback's two stack stores. The result at `0x421ed8` is a writable
   57,344-byte block recorded in the fallback result slot. This trace
   assumes the initial protected globals and guarded stack, an admitted
   first arena below the stack, and the existing two medium mapping
   placement premises. A separate TLS trace starts at that result slot
   and reaches the first destructor-registration branch at `0x421f94`.
   It checks the store of the arena pointer through TPIDR_EL0, the
   registration flag and destructor address, and the initial-status
   branch. It preserves the fallback result word and memory permissions.
   The trace assumes its writable TLS range below the guarded stack
   and a zero initial registration state. Deriving those TLS premises
   across the allocator remains open. The composed continuation from
   `0x421ed8` checks the flags, first destructor node, and native
   epilogue, including return to the linked caller at `0x41dc90`.
   It returns the saved block in `x0`, restores SP and `x19`–`x27`
   and `x29`, and checks the destructor list head, callable entry,
   and argument. This trace requires the backed 208-byte frame with
   the actual saved slots, the saved result, and writable TLS with
   initial state, old flags, and list head all zero. The fallback
   prologue derives its save slots from the real instructions. From
   the local-arena call, the checked allocation trace preserves those
   slots, the frame pointer and caller frame permissions. It also
   preserves the 70 bytes at the fixed startup TLS address
   `0x47eff0`. The proof derives separation from the admitted free
   mapping range and checks the allocator's intervening writes. A
   launch proof derives the initial zero TLS fields from loaded BSS
   and the actual TLS initializer. The allocator-to-return handoff
   preserves the returned block's write permissions. The composed
   theorem starts at `rt_f29` entry `0x421c44` and returns to
   `rt_f18` at `0x41dc90`. It derives the saved frame from the
   original registers, carries the fixed `TPIDR_EL0` through the
   calls and mapping replies, installs the first destructor, and
   returns the writable 57,344-byte block in `x0`. It assumes the
   guarded writable 5,632-byte stack range, initialized TLS and
   allocator globals, the exact arguments, 64 KiB page mode, and the
   admitted fresh arena and misaligned-then-aligned mapping replies.
   The checked caller continuation stores the allocator result, takes
   the nonnull branches, and runs the native table copies through
   `0x41df88`. A process refinement extends the admitted allocator trace
   through this continuation. It checks that the heap contains all 56,352
   bytes of the caller's two original tables, in order. The proof uses
   the backed caller frame and an admitted mapping whose returned
   payload lies below that frame. With the constructor's saved slots
   present at the fallback entry, the composed process trace also checks
   the constructor epilogue. It restores the saved registers and
   stack pointer, preserves the copied heap bytes, and returns the
   pointer in `x0` at either linked decoder continuation,
   `0x419798` or `0x419d78`. A separate lemma derives the slot values
   at the native constructor prologue. From the already refined native
   table results, another checked trace follows staging and the empty
   TLS cache branch into the allocator and back to the decoder. This
   transports the saved slots, TLS fields and allocator words from the
   pair-result point and relates the returned heap regions to the
   captured MIR encodings of both tables. The composed fixed-Huffman
   branch proof starts at the decoder's native `0x41972c` call path and
   returns at `0x419798`. It derives the constructor save slots from
   the prologue, carries memory, page size and thread pointer through
   the linked table builders, and returns both heap objects with the
   captured `Table::new` encodings and the original decoder stack pointer.
   Its premises include the backed guarded stack, initial allocator words
   and empty TLS cache at branch entry, and the same specific mapping
   replies. Startup now also establishes the zero-valued cache word
   at the limit setup. A separate native continuation at `0x419798`
   passes the heap object to `Tables::set`, checks the guarded prologue,
   and reaches the first `Code::set` call at `0x41f4c8`. The loader
   checks all 288 literal/length bytes and 32 distance bytes against
   the fixed code-length sequences. This continuation preserves the
   returned heap pair and reads the same lengths when the read-only
   cells are intact. It assumes the backed caller and callee frame
   and a heap below both. At either fixed input size, the linked
   `Code::set` prologue and its length copy now check through
   `0x41f600`. The proof uses the existing native copy refinement
   to establish all 288 or 32 bytes at offset 1,216 in the destination
   `Code` object. It requires the guarded frame, readable source,
   writable allocation, nonoverlapping ranges, and intact source
   bytes. The checked continuation stores the symbol count in the
   `Code` object, initializes all 578 bytes of the coded-symbol scratch
   array using the native repeat and copy routines, and reaches the
   listing loop header at `0x41f650` with both counters zero. It
   preserves the input slots and copied length bytes. Its premises
   include the backed frame and a separate writable `Code` object.
   The native loop proof checks each of the 288 literal/length and
   32 distance iterations at its fixed index. At the loop exit
   `0x41f6e4`, the scratch list contains every input symbol in order
   and the count equals the input length. The proof assumes the
   readable fixed length bytes at the loop entry. The next native loop
   initializes the 16 histogram slots, walks the symbol list, and
   increments the slot selected by each input length. A checked
   induction reaches `0x41f7b8` with 24, 152 and 112 entries of lengths
   7, 8 and 9 for literals/lengths, and 32 entries of length 5 for
   distances. All other slots are zero. The two loop proofs reuse
   the same checked stack-relative register move and symbolic write
   checks. The remaining parts of `Code::set` compute the cumulative
   ranges, canonical ranks, and words. Carrying startup state through input
   handling, linking the return proof to this continuation, computing
   the populated tables, other allocator paths, and the full decoder
   contract remain open.
   The linked `checksum::block` routine now has an entry-to-return proof for
   chunks up to 4,096 bytes. It reuses the checksum crate's sum invariants,
   checks both packed sums, and restores the caller's saved registers and
   stack pointer. The proof assumes a writable stack and an input slice
   with read/write permissions outside the frame. The linked outer Adler loop
   checks from its first chunk decision to the trailer entry for an
   arbitrary admitted byte slice. The final sums
   match the checksum crate's list-based Adler specification. The proof
   takes the initial Adler state, the output slice, and writable stack space
   for the decoder and its checksum callee as premises. It preserves the
   stack pointer, stack limit, memory permissions, and cells outside the
   combined frame. A composed proof starts at the decoder's trailer path
   after block cleanup. It initializes the Adler state from the final
   cursors, computes the checksum, and stores the byte-swapped Adler-32
   word used for the comparison. It also checks the trailer pointer and
   available length at that point. This takes the decoded output slice
   and the cleared bit reservoir as premises. The linked comparison
   helper checks equality of arbitrary nonempty readable byte windows and
   returns through its link register. The decoder's call at `0x41bfdc`
   has a four-byte comparison proof through the actual return to
   `0x41bfe0`, given the two pointer slots and the four-byte length.
   The composed trailer theorem starts at `0x41bd18` after block cleanup
   and reaches `0x41c050` with the decoder's result tag. It includes the
   distance-one repeat call, the little-endian probe, the expected word
   stores, and the comparison. It accepts exactly when the remaining
   length is four and the trailer bytes encode the Adler-32 of the supplied
   output slice. The proof assumes the final cursors, readable trailer bytes
   when the length is four, disjoint buffers, and enough writable stack.
   On the admitted success path, the theorem now continues from
   `0x41bd18` through the real return to the caller. It checks the computed
   Adler-32 and the result tag, chooses the produced length, and stores
   the output pointer, capacity, and produced length in the caller's
   result slot. The returned bytes match the supplied decoded slice.
   The proof assumes the valid trailer, final decoder cursors, output
   capacity and initialized-length invariant, preserved ABI frame, and
   disjoint output, stack, and caller result regions. Its process-level
   wrapper takes no syscall transitions and preserves the single-thread
   process through this successful tail. For a nonempty successful
   output, a composed theorem follows the native caller to its first
   Linux stdout write request and identifies the entire offered byte
   list with the supplied decoded slice. It also checks the error tag's
   path to the allocator release request or the zero-capacity bypass.
   The native stdout loop also has a process proof from its loop head
   through all partial writes to the cleanup entry. For any supplied
   sequence of modeled Linux replies, successful writes consume the
   exact positive prefix reported by Linux and establish the loop
   invariant for the remainder. At successful cleanup, the concatenated
   stdout chunks equal the supplied output slice. A Linux write failure
   keeps the already written prefix and sets the cleanup status to 1.
   The proof assumes the caller frame, a disjoint output slice shorter
   than 2^63 bytes, ignored SIGPIPE, and a host that supplies a modeled
   reply for each request. The startup proof establishes ignored SIGPIPE
   at main entry. A composed theorem follows the accepted trailer at
   `0x41bd18` through the decoder's ABI return, the caller's slice
   setup, and all stdout writes to cleanup. On a write failure, the
   concatenated chunks and the remaining suffix still equal the decoded
   list. The composition keeps the trailer, caller-frame, readable
   output, and host-reply premises. The composition also passes the
   address and capacity of the owned output vector, the unchanged
   input-vector slots, the unchanged saved caller frame, the frame
   pointer, and the stack-limit register to the cleanup entry. Local cleanup proofs cover both vector destructor
   call sites. Each skips a zero capacity or enters
   the same linked deallocator with the saved pointer, capacity and
   byte alignment. For capacities above 0x3f000 the checked
   deallocator prefix calls `rt_f3` with that exact pointer and
   capacity. Its checked epilogue restores the saved registers and
   returns to the original caller once `rt_f3` returns. The
   `rt_f3` cache scan has a proof for any admitted start and end
   index. Each in-range atomic swap writes the incoming pointer and
   carries the exact displaced pointer to the next iteration. The
   proof preserves all permissions and every cell outside the cache
   table. When the final carried pointer is zero, the native keep
   return restores the saved registers without a syscall. The linked
   sizing instructions choose between the requested capacity and the
   remaining allocation extent less one sixty-fourth. The next
   checked instructions derive the inputs to both band selectors and
   load the selected start index at the scan head. A separate process
   proof follows the linked unmap stub through Linux `munmap` and
   returns to its caller with cells outside the unmapped page range
   unchanged. The nonempty cache displacement now follows both
   native header loads and the address and length calculations through
   this syscall and back to the keep epilogue. This assumes readable
   header words and the mapped allocation geometry at the end of the
   scan. When the unmapped range is disjoint from the saved frame,
   the proof continues through register restoration and returns to
   the actual caller. The cache-band proofs check all 24 unsigned
   comparisons and all 18 terminal index assignments. The composed
   upper and lower decision trees include the dedicated zero and one
   tests. The composed linked proof starts at the cache size choice
   and finishes at the scan loop head with both exact bounds. It
   assumes the requested capacity and remaining allocation extent
   have already been loaded, plus a writable keep frame. A further
   composition starts at the actual keep entry, checks the stack guard,
   and reaches the native scan by reading the allocation header.
   It applies when neither control word equals the nonzero allocation
   pointer, the header is readable and disjoint from the new frame,
   and the cache table is readable and writable. If the scan absorbs
   the pointer, this path restores the saved register frame and
   returns to the original caller without a syscall. If a pointer
   remains at the end of the scan, another theorem follows its header
   into Linux unmapping and then restores the same saved frame.
   These paths compose with large `rt_f7` and either main cleanup
   call site through its actual return. This assumes capacity above
   0x3f000, nonmatching controls, valid allocation metadata, and that
   a displaced mapping excludes the relevant executable and stack
   bytes. The zero-capacity bypass is also verified. The native
   cleanup composition takes verified execution of each release
   at its actual caller state, carries the input vector and saved
   registers across those calls, and emits the exact exit code.
   It includes stdout writing status 0 before cleanup and the
   existing status 1 on the write-failure path. A composed process
   theorem now runs from the accepted trailer through the exact stdout
   prefix, both vector releases, and Linux process exit with that status.
   It takes the saved main frame and verified allocator release
   continuations as premises. The matching-control
   cases now have linked proofs independently for each slot. They
   cover the acquire load, pointer comparison, the CAS that clears
   a matching slot, and the native continuation. Composition of both
   matching cases with the cache scan, the rest of large deallocation,
   and the allocator premises at both calls remain open. For capacities from 1 through 0x3f000 and byte
   alignment, a linked proof follows the entry through the TLS cache
   pointer load. It proves the exact pointer and native call to rt_f15
   when the TLS slot is zero, or the entry to the nonzero cache branch.
   The proof assumes a readable TLS slot separated from the stack.
   Within the nonzero-cache path, separate native checks establish
   the empty-bin and remote release calls, including the loaded mode
   byte and the exact arguments and links. A shared return proof checks
   each continuation after those calls, after the direct release, and
   after the local fast path. It uses the saved rt_f7 frame. A linked
   local fast-path proof reads and decrements the live count, writes
   exactly the counter word at bin + 24, and branches on the updated
   count. It assumes the bin is already selected, its counter is mapped
   for reading and writing, and the counter is outside the executable.
   With the local branch selected, a composed proof also verifies
   both writes that link the block into the free list, then executes
   the decrement and selects its native branch. If the count stays
   nonzero, the proof restores the caller registers and returns to
   the original saved link with exactly those three memory writes.
   The bin fields and block must be readable and writable, and the
   writes must spare the executable and the saved frame. A linked
   theorem now starts before the owner load, checks the acquire load,
   compares the owner with the expected identity, and tests the flag
   if the owner matches. When both checks select the local branch
   and the live count stays nonzero, it composes with the free-list
   updates and returns to the original caller. It assumes the bin
   address, block address, and owner and flag memory are valid.
   A separate native proof computes the slab base from the released
   pointer, reads the shift metadata at slab base + 24, and computes
   the bin address and block pointer for byte alignment. It uses
   the linked AArch64 variable shift and assumes the metadata is
   readable and disjoint from the current frame writes. These proofs
   compose from rt_f7 entry through TLS dispatch, bin selection, the
   owner and flag checks, all local release writes, restoration of
   the saved frame, and return to the original link. This path assumes
   a nonzero TLS cache, a matching owner, a clear flag, and a count
   that stays nonzero. It also requires the stated metadata, stack,
   and nonoverlap premises at the reached states. Establishing those
   premises from real allocation history and verifying the other
   small-release outcomes remain open. The same verified local
   path now composes with either native vector destructor in main
   and hands back the caller state required by the process exit
   continuation. That connection assumes the allocator writes
   spare the executable and the surviving main frame.
   A separate process proof follows the saved status
   byte from `0x412d14` through register restoration, the native return
   to `_start`, and Linux `exit_group` with that exact byte. It assumes
   the cleanup calls have returned with the saved main frame intact.
   Completing the decoder error return and establishing the final cursors from the
   remaining native decoder paths remain open.
5. **Prove emitted functions.** Reuse the MIR function theorem. Check
   linked instructions against MIR one operation at a time. Compose the
   checks through branches, calls, loops, and the runtime. Two strict
   additions in the real ELF have local proofs. One linked leaf routine,
   `Drop::drops_nothing`, has an `Implements` proof with explicit MIR
   lookup, placement, and stack premises. The linked `__rt_fill`,
   `__rt_copy`, and `__rt_repeat` helpers have memory-effect proofs. The
   three call sites in `rt_f26` are checked from the call instructions
   through the helper returns, given the required arguments and memory.
   The linked `rt_f26` routine has a machine-checked entry-to-return result
   for all distances 1–31 and every legal run length, with the caller's
   window and stack conditions. Both kernels checked a shared entry-to-return
   simulation for a zero run at distances 2–31. For positive runs at those
   distances, a separate adapter constructs the actual MIR allocations,
   loads, stores, frees, and loop steps from an explicit access plan.
   The near-match proof for distances 2–31 derives the plan and the
   agreement of every visible byte, including overlapping copies and
   padding stores across multiple iterations, from explicit ABI, window
   ownership, and layout premises. The caller still needs to establish
   those premises.
   The shared distance-one proof covers runs of 1 through 15 bytes from
   the initial writable window and stack premises. It proves exact byte
   effects and stack lifetimes. For longer runs, the MIR denotation
   now reduces to two checked copy loops with explicit temporary
   allocations, loads, stores, and frees. The shared simulation now
   derives the long-run memory operations and access history from the
   initial window, stack layouts, and clean text history. The caller
   still needs to establish those entry premises.
   The linked `rt_f27` near-match dispatch follows the guards, helper
   call, result store, and join. Its shared proof takes the actual MIR
   call step and resumes the caller with the helper's exit witness. The
   distance-one proof also composes with that caller for all runs
   greater than one byte.
   The inline match path for runs bounded by both distance and 32
   checks the shared MIR, native snapshot copy and continuation under
   its window and frame premises.
   The combined dispatch theorem checks both paths from the linked
   guard when the run is at most 32 bytes or the distance is below 32.
   The preceding history guard pairs the native invalid-distance branch
   with the MIR error branch. The next 21 linked instructions compute
   the shift, remaining count, and table index from matching MIR
   inputs. A shared proof resolves the projected MIR table load and
   matches the decoded entry to the native word, given the enclosing
   layouts and initialized table memory. The native dispatch proof
   includes the far-copy loop and its overlapping matches. The shared
   proof follows the far MIR loop and its result assignments, matching
   the output bytes and five result fields at the native join. The
   entry assumptions and later decoder continuation remain open.
   The arbitrary-call `Implements` proof is open. In `__rt_main`, the
   first direct allocator call now has a native proof from an admitted
   first-growth launch, given stack-limit headroom. A checked MIR
   invocation has the same target and typed arguments. The MIR prefix
   proof matches three storage allocations and a linked static lookup to
   the native frame. The first allocator scans all 16 empty cache
   slots, preserves their zero values, restores the saved registers, and
   returns null to main at `0x410e38`. The complete captured MIR scan
   also runs to a provenance-free null using the one KEPT static at
   its linked address. The paired theorem checks the slot addresses,
   the null result, and the empty-cache postcondition. The next native
   call loads and performs a zero-to-zero compare-and-swap on each of
   the two cache control words. The paired source run checks both
   accesses and the unchanged slots at return. The first mapping
   request's success and ENOMEM steps are checked in the native and
   shared process relations under their page, availability, and host
   premises. The symbolic source proof follows the successful sizing
   and control path through both header writes and the allocator return.
6. **Prove single-thread execution.** Establish that every reachable
   system-call instruction has a number that cannot create a thread.
   The direct control-flow audit found no reachable thread-creation call.
   Both kernels checked the syscall number at each of the 14 certified
   sites when execution enters its setup instruction with intact text.
   Every finite modeled process trace from an accepted 64 KiB launch
   preserves executable bytes and permissions, including across ordinary
   CPU steps. Both kernels also checked all 49,152 aligned words in the
   executable mapping and identified exactly 27 syscall instructions. The
   only setup that selects `clone` precedes `0x410720` in `__rt_spawn`.
   No direct branch from outside that routine enters it. The process proof
   establishes one thread with TID 1 and next TID 2, provided each executed
   `RET` targets a checked direct-call continuation. It checks ordinary and
   blocking syscall replies and stack probes. The remaining obligation is
   to prove that the emitted code preserves those return targets across
   every execution, including returns that reload a saved link register.
   The replay covers all 95 linked return forms and proves that a frame
   restores its original continuation when ordinary stores and kernel
   updates avoid the saved word. The check now connects the actual
   paired restore at `0x410640` to the return at `0x410644` and
   proves a trace rule for deriving return guards from a frame invariant.
   The rule requires a matching frame and preserved saved continuation.
   Establishing the invariant at launch and preserving it at every step
   remains open.
   A separate trace theorem checks that every intermediate state between
   two single-thread process states has one table entry and next TID 2.
   The model never removes entries, and a successful clone increments
   the next TID. This covers the composed growth trace through decoder
   entry. The whole-program reachability proof still has to establish the
   syscall and return invariants on every path.
7. **Compose and replay.** Connect the existing codec contract to the
   ELF theorem. Replay both AnTT kernels from a fresh cache. Run the same
   ELF on Grace and record the assumptions and results.
   The exit fragment checks the linked continuation from a returned byte
   in `x0` through the actual `exit_group` instruction. Connecting the
   decompressor's MIR return to this fragment is open.

## Coverage for this ELF

| Obligation | Checked |
|---|---|
| Emitted MIR routines with a caller-facing `Implements` theorem | 1 of 83 (1.2%), with explicit setup premises |
| Optimized repeat routine | Native entry-to-return at distances 1–31. Shared simulation covers all runs at distances 2–31 and lengths 1–15 at distance 1, with ABI and window premises. |
| Optimized decoder match dispatch | Checked end-of-block and reserved length-symbol classification, shared lookup and table loads with layout and memory premises, invalid-distance rejection, inline and far copies, and near-match helper calls through the join. |
| Stored blocks of the 512 KiB fixture | Launch through the second copy return. All 98,304 output bytes match the two original input slices, under the fixture header, placement, and runtime premises. |
| Adler checksum | Native checksum block through return, and final decoder cursors through checksum initialization, exhaustion, and byte-order packing for an admitted output slice. From final decoder cursors and an admitted output slice, native checksum and trailer validation set the decoder result tag. Linking earlier native decoder iterations and proving decoder return remain open. |
| Syscall sites in the audited direct closure with checked syscall numbers | 14 of 14, given entry through the setup instruction and intact text |
| Syscall instructions in the full executable mapping | 27 of 27 identified by the model, including the clone stub |
| End-to-end decompression theorem | Open |

The [per-function inventory](zip-grace/functions.tsv) gives each emitted
function's item ID, symbol, linked address, and progress on its native contract
and its shared MIR `Implements` theorem. A caller can use the latter theorem
once its explicit entry, memory, and placement premises are discharged.

## Reproduce the native run

Use the pinned compiler revision above with the Linux x86-64 compiler
tools from release `rattle-3237c1496` and GNU AArch64 binutils 2.42.
Run these commands from its `rattle/` directory.

```sh
ulimit -s hard
tools/arm64-asm/build.sh
tools/arm64-asm/tests/zlib.sh lean-zip
sha256sum build/arm64-test/zlib/lean-zip/decompress
```

Run those exact bytes on Grace. The recorded 64 KiB runs covered valid,
corrupt, and boundary inputs, a seven-byte pipe read followed by more
input and EOF, and errors on both stdin and stdout. A traced run with a
32 MiB soft stack limit stored 32 MiB. A run with an 8 GiB soft limit
stored the 8 MiB fallback. Both decoded the same valid input correctly.
Two further traces checked the stack-top value against the actual launch
stack, with an empty environment and with populated arguments and
environment. Both traces matched the linked `argv` and `envp` stores to
the launch vector and checked stack growth, six TLS words, the restored SP,
and the successful SIGPIPE syscall.

## Linked fixed-code cumulative counts

The linked cumulative-count proof takes the literal/length or distance histogram
at `0x41f7b8` to the first sorting iteration at `0x41f8ec`. It checks all
15 loop iterations, the terminal first-index store, the occupied-space check,
and the zero sorting index. The theorem supplies the exact first, used, next,
and coded-symbol arrays, preserves the input lengths and permissions, and
requires the existing 1,504-byte frame and a readable and writable Code object
below it and above read-only data. The mathematical totals are 288 and 32 symbols
and 32,768 occupied slots in both cases.

The 64 KiB loader theorem checks the 256 bytes at `0x4401f1` against the
existing codec bit-reversal specification. For both fixed Huffman alphabets,
the native Code constructor proof runs from `Code::set` at `0x41f4c8` to
its epilogue at `0x41faa8`. It carries the exact length bytes, the stored
symbol count, the first and used ranges, and every sorted symbol and wire word.
The premises include backed and separated frame and Code memory, the exact
input lengths, and the intact reversal table.

The fixed calls return to `0x41e068` and `0x41e0a0` with the caller's
original SP, FP, and saved general-purpose registers. The proof derives the
11 saved words from the native prologue, carries them through construction,
and checks their loads and the actual return. The theorem requires the exact
return address set by the corresponding caller. The linked pair proof composes both calls and the whole-code and end-of-block
guards through `0x41e29c`, the first fill setup, from the first fixed
`Code::set` entry and the caller's saved arguments. It shows that the
second constructor preserves the first Code object. The arithmetic bridge
uses the existing codec specifications for lengths, ranks, and words and provides
the upstream `At` witness for every populated sorted slot.
`Table::fill`, decoder execution from launch, and whole-program thread
exclusion remain open.

## Fixed Huffman table fill

The exact native decoder reaches the first fixed-table fill setup from
`0x419798` given backed caller and heap regions and the linked read-only input.
The call constructs the distance-number descriptor and enters `Table::fill`.
Checked steps cover the prologue, callee-save slots, and frame-local descriptor.
Separately, each of the eleven root widening steps calls the checked native
copy routine and duplicates the initialized prefix. The subsequent limit read
and cursor gate either enter symbol handling or advance to another root level.
The bundle also checks the initial root seed, sorted symbol and reversed-code
loads, and the two linked extra-bit arrays against the upstream specification.
A symbol visit from `0x41fcf4` to `0x41fca0` now reads the native sorted
symbol, determines its extra-bit count, packs the entry, and writes the
corresponding root slot at the bit-reversed canonical word. It establishes
the existing codec's `At` relation for that code and preserves cells outside
the root word and the frame scratch interval. The theorem assumes the checked
Code fields, descriptor, linked extra bits, and writable stack and table.
A composite native theorem checks all eleven root levels, skips the four
empty long-code ranges, and restores the caller's stack and saved registers
on return from `Table::fill`. For the literal/length and distance tables, the
root memory represents `filled_words` at width eleven. A companion proof
shows that every root entry carries its unique upstream `At` symbol and exact
packed fields, with no sentinel in either fixed alphabet. The decoder theorem composes the two fills and exits `Tables::set` successfully
at `0x419808` starting from the constructor continuation at `0x419798`. It
establishes both exact root tables, the saved heap pair, and the caller's
frame under explicit memory and linked extra-bit premises. The subsequent
decoder execution and connection to launch remain open.

The first empty-cache path continues through installing the pair, the
actual `symbols` call, and the guarded 1648-byte frame and reader setup to
the refill guard at `0x41e490`. It assumes the initial cache slot, reader
words, caller memory and the previously stated heap and read-only memory
premises. A separate exact native segment runs from `0x41e69c` through
the modulo-2048 root load and direct-hit selection at `0x41e768`.
It supplies the upstream `At` witness for the buffered word and checks
the packed entry visible to the next instruction. The connected wide-refill
theorem now advances the constructor continuation at `0x419798` to
`0x41e7cc`, after consuming the first matched fixed symbol, given the named
stack, input and allocation premises. It checks that the wide refill uses
the original eight input bytes and proves the resulting reader words.
A process corollary follows the same pure steps with one thread. Separate
lemmas check the short-helper call and its returned reader copy. The
short-helper bridge, subsequent symbols and whole-program refinement remain
open. A fresh Grace run of the pinned ELF passed the independent stdin
suite and the stored-growth test.
[Native replay receipt](zip-grace/fixture/grace-fixed-elf-recheck.log)

The wide path connects the original compressed bytes to the existing
buffered-bit and Huffman decoder specifications. For a literal symbol and
a writable in-range output slot, the native path reaches the byte store at
`0x41e844`. The decoded symbol determines exactly the emitted byte and the
number of bits consumed. The captured slow-symbols MIR quote separately
checks the root index, count guard and arithmetic on the admitted consume
path. Its captured MIR root load reads four bytes at the computed address
under the packed-entry memory premise. The linked native lookup derives the
entry from the verified table. An arbitrary-load correspondence remains open.

The [short refill caller replay](checker/) checks the linked helper body
under the slow symbols layout from `0x41e628` to `0x41e69c` in both kernels.
It starts with the checked caller reader words, frame and readable suffix
premises. [Caller replay receipt](zip-grace/fill-last-caller/symbols-replay.log)

A wide-refill match continuation now reaches `0x41ebb4` from the native
constructor under the same heap, stack and reader premises, read-only base
table preservation, and stream witnesses for a valid length and distance.
The proof selects the distance entry from the native root table, derives its
upstream Huffman decode, and computes the linked run length and distance
under the length and distance gates. It gives a one-thread process witness
up to the output-end check. Copy bounds, writes, the decoder loop and
whole-program refinement remain open.

The [short root replay](zip-grace/fill-last-caller/symbols-hit-replay.log)
also composes the short helper with the constructor, refilled Bits and
first root lookup at `0x41e768`. The proof requires readable input suffix
bytes and 176 additional writable bytes below the existing 1,776-byte stack
region. The [short count replay](zip-grace/fill-last-caller/symbols-consume-replay.log)
also checks the branch to `0x41ef38` when bits are insufficient and the
shifted word and reduced count at `0x41e7cc` otherwise.

On the wide first end-of-block symbol, the proof derives the caller's saved
registers and result pointer from the actual prologue and caller. It follows
both result-tag branches, copies the returned bit words and output end, and
restores the frame to return at `0x419b8c`. The stream lemma gives the
codec's end-of-block result with the same remaining bits. As before, the
constructor, stack, memory permissions and stream premises are explicit.

The fixed-match adapter connects the native run and distance to the codec's
`copy_back` step under valid history. The output checks cover invalid
history, distance-bit consumption, the next literal entry preload and
both capacity outcomes. A separate native trace uses the generic repeat
proof through the real call at `0x41ecfc` and joins at `0x41eedc` when
distance is 1–31 and the available slack is at least 64 bytes. That trace
starts after the copy admission checks, with the repeat routine's buffer
and window premises. The other copying paths, the loop and the full
decompressor remain open.

The [short end replay](zip-grace/fill-last-caller/symbols-end-replay.log)
reaches the same caller return after a short refill, with seven available
bits and a source match for symbol 256. It reconstructs the initial saved
registers and preserves their slots through the real helper call. It also
establishes the codec result for this end symbol.

On the wide literal path, the store now leads through the next root preload
and tag dispatch. If the fast routine is skipped because the full input is
shorter than eight bytes or the output capacity is below 322 bytes, the
normal loop rejoins at `0x41e490` with the reduced bit count, updated
window end and original descriptors. The wide entry itself requires eight
readable bytes, so its slow fallback uses the capacity condition. The
literal byte must be outside the frame and table region. A prepared first
repeat match now composes the distance and capacity checks, linked
`rt_f26` copy and continuation payload through `0x41ef80` under the
stated history, slack and window/stack separation premises.

The [dynamic header replay](zip-grace/fixture/dynamic-header-replay.log)
checks the accepted native path from the refill join `0x41a2a4` to
`0x41a388`. It derives the same HLIT, HDIST and HCLEN as the existing
DEFLATE header specification, with a reconstructed reader after 14 bits.
The guard proofs also cover the short-input and invalid-count branches.
Entry from the dynamic block tag, its code-length loop and later decoding
remain open.

The fixed literal proof now composes any finite sequence of admitted wide
literal iterations and a final end marker, starting at `0x41e490` and
returning to `0x419b8c`. It proves the unchanged prefix, each appended byte,
the final output end and reader, and the existing coded-block result.
It requires the source Huffman witnesses, at least 128 source bits ahead at
each loop position, adequate writable output space, and the slow-reloop
condition. Input, table and output geometry and the caller's frame remain
premises at loop entry. The proof gives one-thread process traces for this
case. It leaves general matched and fast iterations open.

The [short iteration replay](zip-grace/fill-last-caller/symbols-iteration-replay.log)
uses the same loop-entry record. It checks the short reader update, both
count outcomes and root preservation. Separate fast-call and return
proofs check the linked arguments, typed result tags and their caller
continuations, including the next slow iteration for a returned More.
The [six error sites](zip-grace/fixture/fixed-symbols-error-replay.log) each
return through the saved frame with the mapped error code. Their proof
accounts for the two result bytes and all 38 copied padding bytes.

The [dynamic HCLEN replay](zip-grace/fixture/dynamic-hclen-replay.log)
checks the ORDER reads, writes and three-bit updates at all 19 possible
indices. The loop proof reaches `0x41a6b8` with exactly HCLEN entries,
using the upstream code-length and reader invariants. It assumes the
checked refill join can be reached at each iteration. The initialization,
refill connection and final code-length array copy remain open here.

The finite wide literal-run proof now also starts at the native fixed-table
constructor return `0x419798`, derives the fixed loop frame, table and
caller state, and returns through the actual saved caller frame. It requires
the allocator and caller premises listed at the constructor cut, with input
below the frame and disjoint from the table and output. The same proof
carries the existing stream witnesses through to the returned reader.
A MIR correspondence lemma agrees on the root index and address offset,
the four actual linked table bytes, direct entry selection, count check,
and remaining word and count. It relates the captured MIR fragments to
these native operations under the supplied table-object association.

The [short terminal replay](zip-grace/fill-last-caller/symbols-terminal-replay.log)
checks an arbitrary admitted short iteration through normal end, an
exhausted invalid result, or non-end dispatch. The [fast no-work proof](zip-grace/fixture/fixed-fast-no-work-replay.log)
follows the actual call, checks both early-stop gates, and returns the
same reader and output end to the slow loop. It requires the linked fast
callee's backed frame. The fast branch that processes symbols remains open.

The native wide HCLEN refill now reaches its join and the next indexed
iteration, reusing the checked reader relation under the explicit
eight-byte input premises. The short refill and proof that each reachable
iteration satisfies its source-memory premises are pending here.

## Saved return addresses and thread exclusion

The single-thread trace proof derives the live return-address and TLS invariants
from launch when successful paired restores load one of 391 allowed normal
call continuations. The static checks cover 76 paired restores. The theorem
excludes the two inner TLS continuations from stack restore targets, where the
required x7 value need not be available. The active-frame lemmas derive membership when intervening steps preserve the
saved slot. Three of the 76 restore sites have an exact three-instruction
process suffix under the saved-word, mapping, and readable-stack premises.
The `Table::new` path also has a frame proof deriving its return slot from the
actual prologue store and carrying it across the recorded write ranges.
The native adapter derives the slot from the checked prologue and body
records. It assumes the body trace, matching frame and mapping premises.
Establishing membership at every reachable paired restore remains open.

## Proof artifacts

The [fixed ELF track](https://github.com/Aphoh/rattle/issues/94) records
process composition and thread exclusion. The [MIR-to-ELF checker](checker/)
reuses this bundle for individual functions and tracks coverage separately.
The [short-refill caller proof](zip-grace/fill-last-caller/) uses the checker
in the decoder's first linked `Bits::fill_last` call. It supplies the
decoder's existing refill continuation and covers one of the five direct
calls on this ELF, under the stated caller and memory premises.

The [replay bundle](zip-grace/) contains the ELF packer, loader and startup
proofs, the combined stdin and mapping patches, and native test scripts.
The [decoder replay](zip-grace/decoder/) checks the captured optimized MIR
and its correspondence to the linked leaf and repeat routines.
Additional proof work and full replay logs live in the ignored local
work directory `rattle/build/zip-proof/`.

See [the backend status issue](https://github.com/Aphoh/rattle/issues/91)
for the merge order of the upstream work on the fork.

### Decoder result commit and corrected dynamic initialization

The fixed-table miss now reaches the real first symbols loop at
`0x41e490` from `0x41972c` through the successful allocator retry
and fixed-table construction. This process theorem retains both
captured Table::new MIR encodings and the caller state that the loop
reads. It assumes the successful mapping choices, the input and
window backing, linked read-only data and guarded stack geometry.

The decoder now consumes the actual symbols result at `0x419b8c`.
The success path commits the reader and output end and then branches
on the saved final bit to cleanup or to the next block header. The
success composition keeps the exact emitted bytes and prior output
prefix when the window is below the decoder stack. The error consumer
carries the exact returned Invalid or TooSmall discriminant and reason
to its cleanup entry. These paths assume the caller frame and, for
the final-bit branch, the saved header word at the symbols return.

The dynamic HCLEN array proofs now use the address established by the
linked initializer, SP + 3583. The earlier checkpoints admitted
SP + 3599 as an input premise. At the actual address, the first ORDER
entry (16) writes to SP + 3599. The initializer at `0x41a388`
runs the linked repeat and four copies and reaches `0x41a3d8` with
all 19 bytes zero and the post-header reader intact. The indexed,
wide refill and optional short refill proofs use this same layout.
The array-to-tree construction remains open.

The fast no-work composition also starts at the normal More tag path,
enters the actual fast call when eligible, and restores the slow loop
head. It assumes the extra guarded fast frame and the native input or
output inequality that excludes work.

### Guarded fast literal work and the fixed-block decision

The fast symbols routine at `0x420cd4` now has an exact linked
direct-literal iteration from `0x420db4` back to that loop head.
The 208 executed instructions test both native guards, gather the
eight bytes, commit the refill words, select the direct table entry,
consume its bits, store the byte, advance the output end and preload
the next root. The theorem assumes the preloaded fixed entry, exact
source bytes, backed stack/table/window and the stated reader bounds.
It proves one iteration. The other fast cases and the induction over
fast work remain open.

For the admitted finite wide literal runs, the fixed constructor and
decoder reply proofs now preserve the saved header word from the initial
fixed branch and read its actual final bit after committing the exact
reader and output end. The first aligned retry also discharges the
fixed table's separation from linked data using its checked 2 MiB
alignment. The final-cache dispatch checks both null tests. When the
dynamic cache is empty and the fixed cache populated, it reaches the
fixed table's native release entry. The release body and its connection
to the trailer remain separate.

The optional mixed HCLEN checker supplies both refill branches to the
initialization-to-exit induction at the corrected SP + 3583 array base.
It requires physical source and reader evidence at each refill.

### Coded-block trailer and dynamic code-builder call

The coded-block success path now carries the staged decoder reader
to the trailer. Starting at the final cleanup join `0x41b74c`, the
native code packs the remaining-bit count, input cursor, and output
end into the trailer slots. The native division and subtraction
identify the checksum boundary as the first whole byte at or after
the final bit position. The existing checksum and decoder-return
proofs use that boundary and preserve the exact output bytes. A
process theorem reaches the real stdout write request with those
bytes under the verified checksum, supported result-frame, buffer,
and nonempty output premises. The table release that precedes
`0x41b74c` and the composition with input and exit remain open.

The dynamic HCLEN proof now follows all 19 bytes through the three
linked copies and the call at `0x41a7ac` to `Code::set` at
`0x41f4c8`. It establishes the code object pointer, length-array
pointer, count and return address, with the exact length-array
contents and preserved source reader. It takes the saved caller
slots and the code object backing as premises.

The optional fixed checker now handles a finite run of wide fixed
literals followed by a short end-of-block refill and the actual
native symbols return. It uses the actual wide and short cursor
guards and derives the exact short readable suffix from the source
memory. The helper stack and the underlying buffer geometry remain
explicit premises.

### Coded stdout drain and exit, and the local fixed table release

From the final native cleanup join, the coded-trailer result now
feeds the existing stdout drain, output/input release and process
exit contracts. The proof carries the exact output bytes to the
drain and the linked exit code under the recorded valid checksum,
caller frame, modeled host and release premises. The separate
fixed literal output adapter derives its exact checksum slice from
the native emitted bytes and the table-release preservation
interface.

The native local fixed table release now checks allocation metadata
and owner equality at the linked acquire load, computes the exact
bin, pushes the freed block, and decrements the page's live count.
When the count stays positive it reaches the real cleanup join.
For zero it checks the linked retire call target, arguments and
return address. The retire body and linking all release outcomes
remain open.

The dynamic code-builder reuses the positive-length code setup and
array copy. The theorem instantiates these helpers for the 19 HCLEN
lengths, sets the native symbol count and initializes the listing
scratch and counters. A generic native listing-count step covers
each three-bit length at an admitted loaded entry. The complete
dynamic listing, measurement, sort and table population remain open.

### Quiet fixed-table release and a valid mixed stream

The quiet local fixed-table release now runs from the final cache
selection at `0x41b28c` to the cleanup join at `0x41b74c`. It
preserves the footer words and output buffer and supplies the process
trace used by the checksum and output proof. The admitted page has
one live table, a matching owner, an empty delayed list, no neighbors,
and the recorded separation of the heap, output and stack. The
connector follows the real local stores, guard branches, retire call
and return.

The linked wide fixed literal proof now includes the case where
the fast helper is called with sufficient capacity but the exact
input cursor forces the no-work branch. The optional checker applies
this to the first nonfinal fixed block of the valid zlib stream
`78016200040400fbff0000000000050001`. It emits a zero byte and
reaches the next block after a short end-of-block refill, with the
CLI-sized capacity and explicit initial native-memory premises. The
stored-path proof now also accepts the branch after the header
dispatch, preserves the preceding output prefix, copies the payload
and returns the existing codec's stored-block result. The connection
from this fixture's second short header to the stored-path entry is
a separate proof.

The same fixed ELF decoded the mixed fixture to five zero bytes in
local ARM64 Linux with 4 KiB pages, independently cross-checked with
Python zlib. Reproduce with
`python3 zip-grace/fixture/mixed-fixed-stored-fixture.py FIXED_DECOMPRESS_ELF`.
The original 64 KiB NVIDIA Grace evidence is recorded separately.

The dynamic listing now follows all 19 code-length entries through
the linked `Code::set` loop and its exit to the histogram start
at `0x41f720`. The proof gives the ordered nonzero prefix, every
occupied slot, exact count and all 16 initially zero histogram
buckets, under the documented caller frame and length premises.

The mixed fixed-then-stored regression uses zlib input
`78016200040400fbff0000000000050001`. A native ARM64 Linux run
with 4 KiB pages compared the unchanged ELF against Python zlib and obtained
five zero bytes and exit status 0. The separate Grace receipt above covers
the same ELF hash with its own fixtures on 64 KiB pages.

`checker/replay.sh --fill-last-mixed-header` checks the concrete mixed
input from the first coded-symbol state at `0x41e490` through the linked
reader, first block commit, and second header to stored dispatch at
`0x4193e4`. The initial symbol state, reader bytes, stack, and distinct
buffers are explicit premises. The first block emits one zero and
takes the fast no-work branch. The second header sets the final bit and
supplies the stored count and cursor. The proof preserves the prior output
and the relevant decoder frame words. Its audit also reaches the quoted
`Bits::fill_last` MIR.

The integrated replay checks the separate concrete stored tail at
`0x4193e4`. With the exact second-header inputs, source bytes and memory
access premises, the native LEN/NLEN checks and copy append four zero bytes
to the first byte. AnTT checks the stored-block contract, the resulting
five-byte output slice, and the reader footer at `0x41b28c`. A generic
exit theorem starts at that cleanup gate and connects the actual quiet
fixed-table release, Adler-32, vector return, stdout drain, and process exit.
Its premises specify the local allocator state, memory disjointness, the
return frame, host stdout replies and releases of the input and output
buffers. Fresh allocator metadata proofs check the original owner, page
and empty-list writes and the preservation needed at the first pop.

The stored-tail proof now establishes preservation of x28, x29, TPIDR_EL0,
and Linux process state through the linked length checks, copy and backedge.
With explicit source read exclusions, it carries the TLS cache,
release-ownership state, allocator metadata, decoder and main caller frames
to the quiet release. The resulting stored-to-exit theorem takes those
premises at stored dispatch and derives the cleanup state. Its success case
accounts for all five output bytes even when stdout writes in chunks. The
failure case accounts for the emitted prefix and exit status 1.

`checker/replay.sh --fill-last-mixed-thread` checks the instructions between
the first fixed symbol and the stored footer and records an ordinary-instruction
trace for that portion. It proves singleton registered thread identity at
every split of the composed path and excludes successful spawn. For claims
about inter-thread ordering, proposed actors must belong to the registered
threads at their respective trace splits. The launch-level form takes a
prefix that reaches the first-symbol state. It proves a property of that
whole supplied trace while leaving existence of the launch prefix open.
Both kernels checked 104,598 items with 49 axiom-free audits in this mode.

The dynamic code-length constructor now reaches `0x41f8a8` and checks all
15 cumulative bins against the pinned reference first-code and occupancy
calculations. The next checks are the code-space decision and canonical sort.

For the 17-byte mixed input, the reference proof evaluates the fixed
literal and end-of-block words with the codec's Huffman theorem. It
evaluates the stored block and applies the upstream parser equivalence
to show that the original `Zlib.decode` returns the five zero bytes.
Under the stated launch and host placement premises, the native startup
and read loop reach the decoder with those exact 17 bytes after an
explicit modeled EOF. With the decoder stack range and separation
premises, the path continues to the linked allocator call for 17,544
bytes. A separate source theorem from the successful allocator return
establishes the first fixed header and exact initial reader state
(count 53 and cursor 7 at bit 3), then reaches `0x41972c`.

A native trace of the unchanged image shows that the initial 17,544-byte
allocation initializes the TLS arena, and the fixed table later uses
another page of that same segment. The proof gaps include establishing
that warm allocation and returning from the allocator on the same
process trace. In particular, the earlier theorem for a fresh fixed-table
mapping has different entry premises and page geometry.

The finite-prefix thread theorem proves that any continuation from the
admitted first-symbol state, up to its exact native footer, emits no
successful or refused thread creation. It covers finite traces that stop
or are interrupted by signals within that segment, as well as traces that
cross the footer. Further runtime activity is covered by separate
contracts. The dynamic constructor also checks the final first-code entry
and the native branch for a code space that exceeds the representable
limit. The native sort body remains downstream.

The integrated replay checks the dynamic canonical sort from the accepted
code-space decision at 0x41f8ec to the exhausted guard at 0x41faa0. It proves
the writes to the sorted symbol and wire-word slots for all 19 input
positions, and preserves the first-code and occupancy arrays. The function
return and caller's complete-tree check follow this boundary.

The quiet retirement proof now uses the same linked rt_f32 body for the
fixed-table caller and the main output-buffer caller. With explicit frame
and local allocator premises, the latter decrements the last live block,
retires the page, and returns to main with the expected cleanup frame.
The fixed-table retirement and stored-copy write exclusions account for
the table and output buffer occupying separate pages in the same segment.
The native warm-allocation route and both return addresses are recorded in
zip-grace/fixture/mixed-native-warm-release.log.

The optional mixed-thread replay derives the first symbol state from the
fixed constructor return at 0x419798. It covers a warm allocation when
given its constructor-state certificate and explicit heap and stack
premises. It also checks a serial launch through the output allocator call
with the selected stdin bytes and modeled EOF. The allocator return
connections and the final input-buffer release remain separate proof
obligations. The optional replay passed 105,730 items and 61 axiom-free
audits in both kernels. The integrated replay passed 119,992 items and
1,009 axiom-free audits in both kernels.

The dynamic code-length proof now returns from Code::set to 0x41a7b0
with the caller ABI restored. The caller reads the actual used[15]
field and accepts exactly 32,768. Underfull and overflow cases reach
the native header-failure join at 0x41b06c. The accepted path builds
the exact Numbers descriptor and enters Table::fill at 0x41fac8 with
the run table pointer. The linked fill and first decoded-length read
follow this call boundary.

For the mixed fixture, there are checked cuts from the cold bin-81
arena initialization to the page miss, and from the bin-81 page
constructor to the medium mmap trap. On the warm bin-87 route, the
existing segment is unlinked and its queue count decremented before
the attach call at 0x42cf24. Given the occupied first page and vacant
second page, the linked page walk selects segment+256, stores the
in-use and held flags, and increments the segment's page count to
two. The cold and warm allocator returns are still open.

The mixed input buffer's large-release proof starts at the actual
main cleanup call. With the exact allocation extent word and an empty
kept-mapping slot at index 16, the native scan inserts the input and
continues to the return path. The preceding quiet output release preserves
the header and cache entry under the stated address exclusions. The
footer-to-cleanup frame threads those words from the exact decoder
footer through Adler-32, vector return, stdout and the success-status
store. It passes those facts to the releases at the reached states.
The output release still takes its local ownership and allocator
premises, and launch must supply the exact input-extent and cache facts.

Both kernels passed 120,727 items and 1,049 axiom-free audits in the
integrated replay. The optional mixed-thread replay passed 105,767 items
and 61 axiom-free audits in both kernels. These use the same fixed ELF
and the existing 64 KiB Grace fixture receipts.

The cold bin-81 proof now connects the linked medium constructor at
0x425c44 to first-page activation at 0x42cff4. It checks the original
mmap, the direct aligned result or an unmap and adjusted mmap, the
segment ABI return, all four initialized headers, and selection of
the first page for 20,480-byte blocks. Mapping success and admissible
placement are explicit. The same ELF's local 4 KiB native trace in
zip-grace/fixture/mixed-cold-medium.log records the retry route. The
64 KiB Grace evidence uses the unchanged ELF and its earlier fixtures.
The warm bin-87 proof separately reaches the refill caller at 0x422588
after resetting and publishing the second page. The cold first-page
block reset and both block returns are the subsequent connections.

The launch proof now carries the actual input allocator's readable
end-header word and all 17 writable input bytes through the two modeled
stdin replies to decoder entry. It establishes the header distance of
1,048,512 bytes directly from the linked stores. The decoder allocator
entry still uses explicit decoder stack headroom and buffer separation.

The actual dynamic header run tables match the codec's base and
extra-bit lists in the ELF and at load time. The wide reader path checks
eight native byte loads, reservoir updates and the first packed HCLEN
root lookup, and proves the resulting symbol obeys the codec relation.
It requires a populated root table and sufficient input bytes.
The native root fill invariant and short reader path remain open.

The integrated replay passed 121,359 items and 1,086 named axiom-free
audits in both kernels. The optional mixed-thread replay passed
105,821 items and 61 named axiom-free audits in both kernels.

The cold bin-81 proof follows the selected first page through the linked
geometry calculation and block reset. It verifies the 519,680 usable
bytes, 20,480-byte block width, 25 reserved blocks and six initial
refill words. This cut uses the placement with the segment below the
allocator frame. The same native reset proof still checks the earlier
bin-87 geometry. A local ARM64 trace of the fixed ELF records both page
resets in zip-grace/fixture/mixed-cold-page.log.

On the warm path, the linked second-page initialization supplies the
actual refill fields, the constructor and allocator restore their
saved frames, and the path returns and saves segment+0x80000 at
0x41de9c. Live warm arena geometry, allocator entry state, and the
enclosing saved frame are explicit premises at the start of this cut.

For the exact mixed input, the checked 64 KiB process launch can now
derive the decoder's 3,968-byte frame and buffer separation after
startup, using a guard budget on the actual main entry and the
successful mapping placement. The proof carries the input header and
bytes to the 17,544-byte allocation call. It models the startup trap
as a separate outcome. The nested allocator frame has its own resource
requirement.

The dynamic HCLEN fill copies the exact linked descriptor and enters
the root table loop using first[1], which is allowed to be nonzero. It
checks the first widening and states the invariant that yields a
populated physical table after all rows are owned. The short reader
checks the fewer-than-eight-byte guard, calls the linked Bits::fill_last,
and joins to the lookup entry given the helper result. The variable
root writes and the short helper's stream correctness are downstream.

Both kernels passed 121,839 items and 1,147 named axiom-free audits in
the integrated replay. The optional mixed-thread replay passed 106,005
items and 61 named axiom-free audits. The independent native Grace
receipts and the ELF hash are unchanged.

The cold launch proof now derives another 6,128 bytes of writable stack
below the reached output allocator entry from a total 12,496-byte guard
budget at the reached main state. It carries the 17-byte stream and its
header through that derivation. A short budget and the startup trap each
have a separate outcome in the statement. With a zero TLS cache and
allocator globals and a successful admissible arena mapping, the proof
follows allocator entry through arena initialization, searches bins 65
through 97, and reaches the linked bin-81 medium constructor. The TLS and
global state at allocator entry and the return of the first cold block
are separate obligations.

The warm proof checks unlinking the second page and restoring the three
allocator frames. Its return witness records the exact pointer, bin
geometry and page owner, with used=1 and the free, remote and neighbor
links clear. The optional replay joins the pointer save at 0x41de9c
through constructor return to the first fixed literal in the mixed
stream. This cut uses the live saved decoder operands and frame at entry.

The dynamic HCLEN builder proves physical coverage of all 2,048 root
rows at width 11 and checks four empty native long levels through the
actual return at 0x41a89c. The caller-to-reader join and the short-reader
stream relation remain open in this checkpoint.

Both pinned kernels checked 122,189 items and 1,179 named axiom-free
audits in the integrated replay. The optional mixed-thread replay
checked 106,143 items with 63 named axiom-free audits. Both replays
used the same fixed ELF as the Grace fixture receipt.

The fixed launch now checks the native startup carry of the first 70
TLS bytes and their initial writable zero state. It also derives five
initial allocator globals at 0x416474 after input allocation and read.
The cold first-page reset carries the native spill footprint. The owner
publication at 0x42d1a4 checks the actual segment store, counts one
active page of four, preserves the six refill words, and preserves
unrelated memory. This cut starts with the first page already selected
and the live arena identifier and its access permissions.

The warm cut now carries the saved decoder frame and allocation
metadata through the actual warm unlink and allocator return. The
optional composition runs to the first literal, with a remaining
endpoint premise that the stack guard register x28 is preserved. The
dynamic HCLEN table return now connects through the linked repeat and
copy calls to the first wide reader lookup and proves its Huffman At
witness. It requires the native saved caller words, backing for the
scratch frame and a separate readable input window.

The integrated replay re-elaborates the TLS, startup return and launch
libraries before invoking both kernels, so changes to their records
are reflected in the cached module objects. An isolated cache recovered
the integrated replay. Both kernels checked 122,359 items with 1,186
named axiom-free audits. The optional replay checked 106,876 items with
65 named axiom-free audits. These are checks of the fixed ELF identified
above, with the existing Grace fixture receipt as the native run.

For the exact mixed stream, the checked launch now reaches the native
first-block refill at 0x422588. The trace checks the initial TLS and arena
state, the arena sweep, and both the aligned medium mapping and a
misaligned mapping followed by an admissible adjusted retry. It retains
the input header, bytes, and kept slot through the linked segment
owner, queue, page owner, empty bin-81 insert, and two constructor
returns. The theorem takes an actual launch guard budget and valid
placement responses at reached kernel requests. It carries the saved
304-byte allocator frame, native refill words and writable payload.

The linked first-block refill proof now takes the block width and
reserved count as parameters. It checks the native division for widths
greater than 4095 and one-block allocation with positive reserve. The
old 57,344-byte, nine-reservation callers use the same proof.

The optional replay carries x28 through the warm allocator and proves
the mixed path from its saved table pointer through first literal,
stored block, trailer check, stdout and quiet heap release. Its remaining
resource premises concern the reached decoder ABI and heap metadata,
output close, and the host stdout responses. The dynamic HCLEN proof
links the first wide lookup to the run-base table and input stream. It
checks the remaining-capacity guard and the invalid first repeat-16
branch.

Both pinned kernels checked 122,933 items with 1,202 named axiom-free
audits in the integrated replay. The optional replay checked 107,603
items with 74 named axiom-free audits. Both replays used the fixed ELF
from the Grace acceptance receipt.

The launch proof for the mixed fixture now reaches the decoder at
0x4189a4 with the actual successful output allocator result and the
original pointer, 17-byte input and 17,544-byte capacity. It checks the
first block pop, restored allocator ABI, initial TLS destructor
registration and cached arena pointer, linked vector fill and rt_f11
two-word return. The result carries the zeroed output, input header and
held slot, exact guard and thread pointer, and memory preservation
outside the explicit refill, stack, TLS and output writes. The optional
replay derives one registered actor and excludes successful spawn along
this launch-to-return witness, including its modeled startup-trap
alternative.

The optional warm suffix now starts from the actual queue unlink at
0x425c44 and checks the first literal, stored block, trailer, stdout and
all three releases. Its typed resource premises describe the actual
reached frame and quiet page/output cleanup. Host stdout responses
determine the final status. The launch proof and warm suffix meet
through a separate warm entry proof and its backing obligations.

The dynamic HCLEN proof now executes successive wide table lookups and
length writes, preserving the upstream successful codec result, decoded
prefix, zero tail, cursor and reservoir. It reaches either the lengths
completion at 0x41af28 or the short-refill branch at 0x41aab0. The latter
cut checks the linked call to fill_last. The short refill's native
return-to-loop proof is separate.

The integrated replay accepted 123,924 items and 1,224 named axiom-free
audits in both pinned kernels. The optional replay accepted 108,757
items and 77 named axiom-free audits. Both used the same fixed ELF as
the native Grace receipt.

## One launch through warm queue entry

The launch's 170,816-byte decoder reservation now follows the same
native cold allocation through both mmap choices into the warm queue
unlink. The launch tree proves the stack's address ceiling, derives
the disjoint mapping order, and checks that each split of the reached
process history has one registered actor and an unchanged next TID.
The model still needs a proof ruling out refused clone attempts and
all executions outside this traced prefix.

The optional mixed proof carries the native decoder and main ABI
save words and memory permissions from the cold return to the
pre-copy state at `0x4193e4`. It derives the reached caller's saved
frame and several destructor resources from the established backing.
The remaining return-frame and allocator cleanup obligations are
explicit assumptions at the reached states.

The dynamic HCLEN driver proves progress through both wide and short
length readers, reaching completion or the short rejection branch.
The completion proof checks the arguments to the linked
`Tables::set` and then the first literal `Code::set` call. Reachable
short-reader backing, wide run admission, and the final frame/count
premises remain in the theorem.

The medium allocator also checks seven linked paired-restore sites,
covering ten caller variants. Each checked epilogue supplies the
saved return target and its `ReturnsInTrace` witness under the
corresponding frame assumptions. Together with the earlier wrappers,
this covers nine of the ELF's 74 paired 16-byte restore sites. Coverage
counts static sites with conditional wrappers.

Both kernels accepted 124,923 items and 1,251 named axiom-free audits
in the main replay. The optional mixed and thread replay accepted
110,922 items and 87 named axiom-free audits. Both used the fixed ELF
from the native Grace receipt.

## Conditional launch-to-exit proof for mixed input

The mixed fixture theorem links the original ELF launch through the
native mixed fixed and stored blocks, trailer check, stdout handling,
input and output destructors, and the process exit. Its runtime
conclusion agrees with the existing codec on the fixture's five zero
bytes. The theorem proves that every step of the constructed execution
belongs to one registered actor. Its premises still select launch
stack and guard bounds, allocation placements, and stdout behavior,
and require evidence for the saved caller and allocator resources at
the reached cleanup states.

The required fixed-code data now follows from the exact ELF's mapped
read-only segment and preservation across every modeled process step.
The dynamic HCLEN proof handles the admission or rejection decision for
both the wide and short readers. Its guarded stack and original split
count words now flow from the length-loop entry all the way to the
linked literal code-set handoff. The short-read backing at each
reachable call remains explicit.

The optional checker can reuse the elaboration cache. It selects the
current import closure from the frontend report and checks those exact
objects in both kernels. The replay streams the named axiom receipts.

The main replay accepted 124,996 items and 1,260 named axiom-free
audits. The optional replay accepted 110,961 items and 88 named
axiom-free audits. Both checked the same fixed ELF used for the native
Grace fixtures. Whole-program thread exclusion and the full
decompression contract remain open.

## Reusing the executable proof across architectures

The portability target is one proof for a Rattle program. The backend
checks the emitted code against `RattleFunction.Implements` and supplies
the call and runtime facts used by the shared process proof. Custom
assembly supplies its own proof of the same function contract.

| Boundary | Shared proof | Target obligation |
| --- | --- | --- |
| Functions and calls | MIR contracts, `Processor`, `Implements`, and call composition | Relate decoded instructions, ABI arguments, results, and the frame to MIR |
| Heap | `rattle/library/heap` ownership and allocation proofs | Check the emitted heap functions and provide the map, unmap, and memory-effect contracts |
| Linux services | `RattleThreads.Stubs.Does`, the shared Linux call table, and `FollowsSourceAt` | Classify the native request and prove the accepted or refused reply and its memory effects |
| Executable | Shared process simulation and the existing CLI I/O contract | Check ELF loading and link the actual entry, calls, and runtime stubs to the process |
| Thread exclusion | `IsNeeded starts_thread` requires a reachable MIR spawn | Show every native clone request enters that shared service before the kernel replies |

The first integration cut is the actual fixed ELF's stdin request and
reply. Use the checked native trap arguments and the shared `read` row
to produce a process transition at 64 KiB. Keep the host, matched state,
and executable placement premises explicit. The existing 4 KiB caller
continues through the same parameterized adapter. Next use the same
construction at the first mmap and at a linked heap-function call. Its
`Implements` result should let the existing heap proof replace the
corresponding state-specific caller premise.

The acceptance check has two targets and two native layouts. Replay the
same program proof on x86-64 and AArch64. Rebuild the AArch64 fixture with
different register allocation or stack placement and replay it without
editing program lemmas. Keep the exact Grace ELF, its fixture results,
and both-kernel replay as a separate, fixed regression.

## Shared stdin exchange and exact mixed trace

The fixed ELF's first stdin request enters the existing shared Linux
`read` service. The native and shared return paths write the same
bytes for a selected successful reply of at most 262,144 bytes. The
linked proof uses the incoming process match, the host's SVC bytes and
service binding, and the shared Linux read row. Both kernels accepted
83,636 items and three named axiom-free audits for this exchange.
The return adapter also reestablishes the shared process match at
`0x4383b8` with the incoming shared history and read-row binding.
Its generic return proof handles successful and errno replies.
Both kernels accepted 83,651 items and two named axiom-free audits
for the return and linked match.

The selected mixed run now excludes both successful and refused clone
events from original launch to process exit, including its modeled
startup-trap branch. The proof checks the allocator system calls,
blocked writes and their replies, and both buffer releases using the
actual process trace. Both kernels accepted 111,830 items in the
focused audit. The theorem retains the stack and mapping premises,
stdout host, the saved main frame pointer, and reached pre-copy
allocator and input-release facts. It covers this selected execution.

The native dynamic table proof checks the cumulative counts and
`first[16]` store. It follows the real conditional branch to the
sort entry at `0x41f8ec` or the overflow path at `0x41faa8`.
The decoded and HCLEN paths share one cumulative invariant. Both
kernels accepted the cumulative and branch audits.

The same frozen ELF passed another native Grace run on December 21,
including 14 boundary and I/O cases, the mixed execution's input,
and a 524,237-byte output. [Grace replay](zip-grace/fixture/grace-fixed-elf-20261221.log)

The replay also tracks the actual syscall number at each native
process step. On the selected mixed run, the existing proof of no
spawn events and the reached exit or modeled startup trap together
exclude native `clone` and `clone3` requests. An unmodelled syscall
would enter a terminal fault that cannot lead to either outcome.
On immediate EOF the same adapter now covers the native execution
from the input mmap request through the blocking EOF exchange,
decoder rejection, release, and status 2. Coverage of raw
thread-creation requests across every possible execution remains
open.
[Native syscall proof](zip-grace/NATIVE-ATTEMPTS.md) · [Mixed replay](zip-grace/fixture/mixed-linux-audit.txt)

## Reusable checks on real linked code

Both kernels checked an ARM64 function adapter that assembles
rights-aware execution fragments, an entry frame, and a typed call
continuation into `RattleFunction.Implements`. The proof exercises
a linked `hello` body that calls the shared `write` service, and a
scalar add body. The fixed ELF's first native stdin exit also resumes
through the same shared process continuation. Its incoming process
match and linked service binding remain explicit premises.

The MIR step now checks that a complete, spawn-free function table
cannot admit a thread-creation service. Applying that fact to the
fixed ELF requires the full compiler-produced table and the native
process refinement, including classification of every native attempt.

A small [MIR handoff experiment](checker/mir-handoff/README.md) used the
same frontend theorem to run a fixture on x86-64 and on Grace. The
Arm emitter consumes the units exported by `rattle verdict --mir`.
The fixture returned 42 on both targets. This checks the build handoff
and native execution. The linked machine code still needs a certificate.

The integrated replay checked 126,611 items in both kernels and audited
32 changed roots with no axioms. The optional mixed-process replay
checked 111,977 items and audited 105 roots with no axioms.

## Complete compiler input for thread exclusion

The exact PR 27 producer now captures both whole-program optimizer
units and checks that decoding and serializing them returns the same
bytes. The stock listing tool quotes every one of the 792 declarations
with a function ID. The emitter then consumes those decoded units and
reproduces the pinned assembly byte for byte. Both kernels checked the
quoted MIR's thread-service exclusion theorem. A negative test inserted
a spawn operation in a function absent from the linked listing. The
complete-table check rejected the change.

| Captured input | SHA-256 |
| --- | --- |
| Serialized complete optimizer units | `d1ac682c41a3376f7b9900f0d7b57a3158d6802f1e9054b7088e773d848577de` |
| Quotation | `9914fd38873c588447ac477a27af6422bf61725bffe12f70ce1d69c1930cfdfd` |
| Function ID ledger | `2f5ecc933d836e60d15766aa8742998736781a2420c77e34ff4a7c107e003882` |
| Emitted assembly | `83671681842b8b74676a7c4c2e758a5beb84853826e6dfe92ee2d37e725d54cb` |

The producer and quotation establish reproducible provenance. The
machine-checked theorem checks the concrete quote. To apply it to every
native attempt, the linked process proof must supply the simulation
and cover the native thread-creation entry points. [Capture and replay](zip-grace/complete-mir/README.md)

The dynamic distance proof now reaches the real `Table::fill` call
from the admitted decoder guard, preserves the decoded `Code`, and
checks the first widening. The two initialized root slots hold the
sentinel 511. There are 2,048 root slots and this cut has populated
zero canonical symbols. The next steps are symbol writes, complete
widening, long-code storage, and return. [Distance replay](zip-grace/fixture/dynamic-distance-fill-seed-replay.log)

## Shared ordinary calls

The function refinement now uses the same entry and return lemmas for
an ordinary MIR call on either target. The Arm adapter checks the linked
branch, frame, and argument encoding before using the shared rule. For
the fixed ELF it proves that the word at `0x418e30` calls
`Bits::fill_last` at `0x41c554`. A typed callee result returns to
`0x418e34` with SP and the callee-saved registers restored.

Both kernels accepted the shared and linked call rules. The fixed call
instance still requires the caller's MIR invocation and a match of the
actual operands and frame to that invocation. The callee's rights-aware
body implementation is also open. [Ordinary call replay](zip-grace/fixture/grace-ordinary-call-replay.log)

## Native thread-creation attempts

The complete-table theorem now composes with the Arm service classifier
at a ready SVC. For a matched process, the proof excludes the raw
`clone` and `clone3` call numbers, including any attempt that would
have received a refusal. It covers all constructors of the modeled
native process step. The launch theorem needs the shared source
refinement and a match at each reached ready SVC that carries one
of those numbers. A whole-run step simulation can supply these
matches. [Native thread-number replay](zip-grace/fixture/native-thread-number-replay.log)

On Grace with 64 KiB pages the frozen ELF decoded a dynamic block with
two 12-bit distance codes sharing one 11-bit root slot. Python zlib
independently decoded the same eight bytes. The fixed ELF returned
status 2 with empty output when the second distance code was truncated
or the trailer was corrupted.
[Fixture generator](zip-grace/fixture/dynamic-long-distance-grace.py) ·
[Grace replay](zip-grace/fixture/dynamic-long-distance-grace.log)

The dynamic distance-table proof now fills all 2,048 root slots
through width 11. It checks the physical entries against the modeled
root and checks that every accepted short `At` prefix selects its
packed symbol and extra-bit count. It reaches the linked long-code
loop with width 12 and no subtables allocated. The proof starts from
the admitted decoder guard and assumes the stated decoded `Code`,
distance extras, and frame backing. Long entries and the linked
return remain open. [Width-11 replay](zip-grace/fixture/dynamic-distance-short-root-replay.log)

## Shared process exit

The linked continuation at `0x410034` masks the result, sets the
native exit syscall number, and reaches the SVC at `0x41003c`. The
page-aware exit adapter uses the existing shared `ends_process`
service and proves the same exit status. It composes native steps,
shared steps and the final process observation at 64 KiB. The proof
starts from an incoming process match, a matching host code map, and
the reached main result. [Exit replay](zip-grace/fixture/grace-shared-exit-replay.log)

## Matching the checked MIR rewrite

The captured pre-optimization input has 603 functions. The optimizer
changes 446 and adds 189, leaving 157 unchanged. The replay checks the
complete row partition and unmodified metadata. The shared MIR
optimizer theorem now proves the actual isolated rewrite of
`Tables::drop` directly. The whole-table theorem discharges that row
and uses the same shared composition rule for the others. It still
requires the instance map and derivations for the other 634 changed
rows. The compiler replay reproduces the fixed assembly from the
captured inputs. [Optimizer replay](zip-grace/fixture/fixed-optimizer-replay.log)

## Checked operands for the linked refill call

The exact 19-instruction setup reaches the call at `0x418e30`. The
proof takes X0, X1, X2 and X8 and the reader's three saved words from
that state and constructs the shared `Passes` witness for
`Bits::fill_last`. It uses the quoted MIR call and returns a
continuation writing local 97. The caller's live MIR state, register
and load agreement, private frame, and pointer provenance are still
premises. [Refill call replay](zip-grace/fixture/grace-refill-passes-replay.log)

The long-distance proof checks the initial sentinel for a prefix with
no short code, then follows the native allocation branch and writes
the subtable index into the correct root word. A separate native rule
checks a physical subtable replica store and applies to either
alphabet. The proof still needs the intervening sentinel initialization,
the same-prefix reuse path, and loop composition.
[First long writes](zip-grace/fixture/dynamic-distance-first-long-replay.log)

## Shared launch state

The launch adapter constructs the shared host's initial immutable bytes
and memory rights from the ELF modeled loader. Its Grace instance checks
the executable permissions for every address and constructs a matching
one-thread shared state for each launch admitted by the 64 KiB model.
It then reuses the pure-step checker from the entry point through the
first native `prlimit64` request. The host's routine, static and
instance bindings still come from the caller-supplied link information.
The next boundary is the matching syscall reply and its memory writes.
[Launch replay](zip-grace/fixture/grace-shared-launch-replay.log)

The refill predecessor now checks the live MIR from the ordered
short-input loop guard to the native-call boundary. It proves the
remaining-length test, constructs both arguments, and preserves
the input slice's original block provenance when adding the header
offset. A shared memory-agreement rule transports the relation
across the 40-byte stack write given privacy and live-byte evidence.
The earlier loop-entry match and the compiled callee remain open.
[Refill predecessor replay](zip-grace/fixture/grace-refill-predecessor-replay.log)

The fresh long-code subtable proof reuses the checked repeat helper
after writing the first sentinel. It follows the four native copies
and the allocation count update. At the first allocation join, the
chosen root still points to the subtable and all 16 entries hold
sentinel 511. The reuse branch and transition from the join to the
packed entry store are separate obligations.
[Sentinel initialization replay](zip-grace/fixture/dynamic-long-sentinel-replay.log)

The page-aware copy proof now checks the first `prlimit64` reply.
It reuses the shared kernel's size service, matches the native writes
to all 16 reply bytes, and returns to the linked instruction after
the trap with matching process state. The launch theorem joins this
reply directly to the checked entry path.
[First limit reply replay](zip-grace/fixture/grace-first-limit-reply-replay.log)

The startup simulation follows the first size reply through the
runtime's stack-default update and return to `_start`. It then
uses the same pure-step adapter for argument setup at the linked
`__rt_find_top` entry. The continuation still needs the argument
and environment loops, TLS initialization, and the remaining
runtime services composed through main entry.
[Return replay](zip-grace/fixture/grace-shared-return-from-limit-replay.log)

The optimizer behavior theorem now takes the mapping budget explicitly.
The 4 KiB entry point still passes the existing optimizer regression
suite. Grace uses the same theorem at 64 KiB with the maximum mapping
request supplied as a model parameter. The concrete single replacement
still checks directly. The full pre- and post-optimization relation
still requires the other row proofs and an instance map.
[64 KiB optimizer replay](zip-grace/fixture/grace-optimizer-mapping-replay.log) ·
[4 KiB optimizer regression](zip-grace/fixture/optimizer-4k-regression-replay.log)

The refill callee's entry check uses the shared `IsCall` and ABI
argument witnesses to derive writable private stack space. It checks
the six actual instructions at the linked entry through the guard and
exposes the caller's saved x19, x20, x29, and return address. The
`Implements` composition still requires the body and return
certificates after the guard. The result applies at any admitted
caller of this compiled function.
[Refill callee replay](zip-grace/fixture/grace-refill-callee-replay.log)

The native registration theorem derives a second single-thread fact
from absence of clone attempts. For any finite trace from the frozen
launch with no such attempts, the thread table has one entry,
the next thread ID remains 2, and only scheduling slot zero can be
selected. The proof checks each of the 23 native step constructors.
The universal launch proof still needs to supply absence of thread
attempts and the linked source simulation.
[Single-registration replay](zip-grace/fixture/grace-single-registration-replay.log)

The same-prefix branch now checks reuse of an already allocated
long subtable through the descriptor and sorted-code reads. The
linked packing loop has a separate proof through its first physical
replica write. The two concrete fixture codes share root index 2047
and select neighboring entries. The fixture-specific connection
through the native Numbers branch and the general table invariants
for allocation ownership, replica coverage, and rank progress
remain open. [Reuse and replica replay](zip-grace/fixture/dynamic-long-reuse-and-replica-replay.log)

The launch simulation now continues through the modeled argument and
environment scan loops in `__rt_find_top`. The proof reuses the
native loop lemmas instantiated with a pure syscall relation.
[Argument and environment replay](zip-grace/fixture/grace-shared-args-env-replay.log)

For the concrete pair of long distances, the second code now has a
linked trace from subtable reuse through the actual Numbers lookup
and the first write to odd lane 1. The trace checks one of the eight
replicas for this code under its pre-state premises.
[Second-distance replay](zip-grace/fixture/grace-long-distance-fixture-chain-replay.log)

The shared startup path checks both initial stack scans and the return
from `__rt_find_top`. It covers a zero stack-top result and scanning the
last argument or environment string when present. The next linked call
stores `argv` and `envp` in the runtime globals at `0x460050` and
`0x460058`. Pure native tails use the same process adapter from the
post-`prlimit64` state, with the concrete loader and 64 KiB mapping
premises carried through both paths. Startup after the stores remains to
be composed.
[Stack-top return replay](zip-grace/fixture/grace-find-top-return-replay.log) ·
[Argument stores replay](zip-grace/fixture/grace-argv-envp-stores-replay.log)

The startup path now carries both empty and nonempty argument and
environment paths into the auxiliary vector and program-header scan.
It uses the checked TLS runtime to establish `TPIDR_EL0 = 0x47eff0` and
then reaches the second `prlimit64` trap with a checked frame and
request registers. The same shared process relation follows each pure
suffix. The reply to the second query and the later sizing and mapping
services still need to be connected here.
[Argument bound join replay](zip-grace/fixture/grace-argument-bound-join-replay.log) ·
[TLS and query replay](zip-grace/fixture/grace-tls-second-limit-replay.log)

The optimizer replay now checks 78 of the 635 changed or added MIR
rows. The issuer derives certificates from both captured tables for
identical bodies and local renaming, then the kernel checks each
certificate against the existing optimizer rules. Applying only those
78 changes preserves the behavior contract. Whole-table preservation
still needs 368 replacement proofs, 189 added-function proofs, and the
instance relation. The row ledger covers all 792 optimized functions.
[Row ledger](zip-grace/optimizer/ledger.tsv) ·
[Optimizer replay](zip-grace/fixture/grace-optimizer-row-batch-replay.log)

The linked short refill now runs from the successful guard to the
actual caller return for all zero-to-seven-byte cases under the supplied
argument and frame conditions. The projection returns to the shared
process relation and the ABI lemma establishes the typed 24-byte reader
result from the native loads. At EOF the reader is unchanged. This
checks the short path at this call layout. It still needs the live MIR
steps, ownership transport, and the shared function return rule.
[Refill replay](zip-grace/fixture/grace-refill-postguard-replay.log)

The long dynamic Huffman table proof now covers every replica in the
linked loop for widths 12 through 15. It states exactly which lanes are
written and preserves every cell outside their footprints. For the two
width-12 fixture codes, all eight writes for each parity are checked
and the opposite parity is preserved. The proof also checks the native
advance to the next rank. Full table ownership and composition with the
general decoder remain open.
[Replica loop replay](zip-grace/fixture/grace-long-replica-loop-replay.log)

The second stack-limit reply reuses the same shared size-service proof
as the first. The native main frame establishes that the 16-byte output
buffer retains the loader's permissions. The simulation matches the
write to that buffer and resumes at the next linked instruction.
[Second stack-limit reply replay](zip-grace/fixture/grace-second-limit-reply-replay.log)

The shared startup replay now matches every admitted 112-byte
`sysinfo` answer. It checks the native output buffer and the exact
copy and return, then matches the two memory-size clamps and carries
the main frame to the start of the relocated clamp. The existing
shared kernel permits all bytes in the model's `sysinfo` answer.
[Memory sizing replay](zip-grace/fixture/grace-sysinfo-clamps-replay.log)

The shared process simulation carries the native launcher through the
relocated clamp to the stack-loop entry `0x4105dc`. It supplies the
existing `StackLoopReady` input for the native probe proof, including
the preserved frame, pre-clamp memory below the sysinfo buffer, TLS,
and the bound on the top slot. The next composition must follow stack
growth and refusal paths in the shared process model.
[Stack-loop entry replay](zip-grace/fixture/grace-stack-loop-ready-replay.log)

The optimizer's fresh-function descriptors now identify the exact
source callee and generic arguments for all 189 fresh IDs. The replay
checks the source lookup, instantiation and layouts for each start
and uses this concrete instance map for whole-table composition.
Fifteen new rows pass the generic-copy derivation, for 93 of 635
changed or added rows checked. The open set contains 368 replacements
and 174 fresh derivations. Producing the descriptors with the pinned
compiler reproduced all eight recorded artifacts, including the
assembly, byte for byte. A descriptor redirected to a different source
function with the same generic arity was rejected.
[Row ledger](zip-grace/optimizer/ledger.tsv) ·
[Origins](zip-grace/optimizer/origins.tsv) ·
[Producer replay](zip-grace/fixture/grace-optimizer-origins-producer.log) ·
[Kernel replay](zip-grace/fixture/grace-optimizer-origins-replay.log)

For an arbitrary linked canonical prefix with an already allocated
long-code subtable, the native replica loop now establishes the codec's
`Owns` predicate for the selected row. It reuses the pinned codec's
`put_long` to advance `Linked` to rank `k + 1`, following the native
rank advance through `0x41feb4`. The proof preserves every root word
and every word in the untouched subtable rows. It assumes the exact
native packing inputs and the incoming `Linked` invariant. The
fresh-link allocation case remains open.
[Codec ownership replay](zip-grace/fixture/grace-long-codec-ownership-replay.log)

The short refill proof now reaches the first real MIR scratch
reservation at SP−136 under the shared function rule, including
arbitrary skipped allocation IDs. At return, a separate adapter
establishes `IsExit` from the typed native reader result, restored
SP and LR, and the shared frame with all temporary slots freed. The
intervening memory schedule and the composed function proof remain open.
[Refill frame replay](zip-grace/fixture/grace-refill-live-frame-replay.log)

One full stack-probe retry now follows the linked native instructions
to the `rt_sigprocmask` trap, matches its `EFAULT` reply in the shared
kernel, and follows the actual halving path back to the loop head.
The returned state satisfies `StackLoopReady` and the checked retry
size equation, so later iterations can reuse the same proof.
[Stack retry replay](zip-grace/fixture/grace-stack-retry-shared-replay.log)

The shared launch trace now covers the complete stack-probe loop for
the checked growth-or-refusal policy. It uses the seven-refusal bound,
projects a successful growth with the shared stack-claim rule, and
matches the pinned `brk` as the shared overflow outcome when space is
insufficient. After growth the checked pure tail restores the caller
at `0x41002c`. The theorem assumes admitted loader geometry, 64 KiB
mapping accounting, a shared stack room within the original native
stack boundary, and an arbitrary admitted `sysinfo` payload.
[Stack-loop replay](zip-grace/fixture/grace-stack-loop-complete-replay.log) ·
[Restored startup replay](zip-grace/fixture/grace-startup-restored-replay.log)

The short-refill entry now shares the captured caller and callee type
catalog. Adding the pinned string and never declarations makes the
callee's actual start check pass. The proof composes the linked entry,
both MIR reservations, and the first scratch allocation, and derives
the return word equalities from one projected 24-byte result. The full
entry-to-return function composition remains open.
[Shared catalog replay](zip-grace/fixture/grace-refill-catalog-replay.log)

The linked fresh-allocation branch now installs the root pointer,
initializes all 16 cells of the new subtable, updates the allocation
count, and applies the pinned codec's `linked` proof. For a long
distance symbol in 0 through 29, it also follows the exact native
Numbers lookup, reads the extra-bit count from the linked table, and
applies `put_long` after the replica writes. The composed proof returns
at the next rank with the other subtables preserved. It takes the
canonical prefix, the empty root slot, and the stated memory backing
as premises. The two-symbol fixture uses the same lookup proof.
[Long-distance insertion replay](zip-grace/replay.log)

The native fresh and existing-subtable branches share the proof from
the resolved row pointer at `0x42009c` through insertion and advance
to the next rank at `0x41feb4`. The existing-row proof derives its
readable pointer from the codec ownership invariant and preserves the
other rows. The general long-width loop still needs to supply each
next rank and join the finished table to the decoder.
[Existing-row replay](zip-grace/replay.log)

The long-width control proof reads the cutoff and ranked wire word from
the native table backed by the canonical codec invariant. For widths
12 through 15 it checks the linked branches that prepare the root
address or advance the exhausted width. The word preparation preserves
table ownership and writes the wire word and root index in the two
expected stack slots. The codec proof classifies the root entry as
empty or an already allocated subtable link.

Starting at the native width-12 rank test with a canonical distance
alphabet of at most 30 symbols and a matching prefix already built,
the checked loop processes every remaining rank through width 15.
Both insertion branches preserve the frame permissions and distance
descriptor needed by the next iteration. At the actual epilogue
entry, the native table agrees with a table satisfying the existing
codec `Filled` contract.

The accepted dynamic distance-table call now reaches its actual ARM64
return at `0x41e330`. The proof decodes the checked short-root words into
codec entries, establishes the initial long-loop invariant, and carries
the frame pointer, guard, permissions and saved words through the
existing epilogue. The returned state retains the checked table backed
by the codec `Filled` contract. The canonical code witness comes from
the measured and sorted fields at the decoded-code boundary. The
initial ownership models the actual bytes in unused subtable slots,
so a later dynamic block may reuse the storage. A new link initializes
its row before it becomes visible to the codec. The outer caller
still needs to establish the code and frame premises and carry the
returned table into decoding.
[Dynamic distance-table return replay](zip-grace/replay.log)

The short-root comparator now has one symbolic proof for ranks and
cutoffs through 288. This covers both distance and literal alphabets
and replaces the finite distance-pair enumeration.
[Short-root gate replay](zip-grace/replay.log)

The second dynamic table call at `0x41e330` now runs through all
eleven literal short widths. It shares root initialization and
rank iteration with the distance table. The long-code Numbers
proof also shares its control-flow and memory contract across the
two descriptors. It checks the zero-extra branches and the
bounded table read. The existing distance-table return replays
through that lookup.

The literal table now returns at its native site `0x41e3bc` with
the original `Filled` contract. It shares the ownership bridge,
fresh and reused row insertion, long-width induction, and
saved-register epilogue with the distance table. The two call
theorems accept their respective native code fields and backed caller
frames. The remaining join must derive these premises from the
same reached dynamic header and carry both returned tables into
the decoder.
[Dynamic table return replay](zip-grace/replay.log)

The accepted dynamic-table path now completes the distance fill and
the literal/length fill in succession. Each fill preserves the other
table's storage. The checked `Tables::set` return carries the two
codec tables, restored frame, and saved decoder words through the
linked call to the symbol decoder at `0x41e3e0`. The theorem begins
with the table guard accepted and requires the measured and sorted
code fields, backed caller frame, and bit-reader words. The dynamic
header must still establish those premises, and the symbol loop
must consume the returned tables for arbitrary admitted input.
[Dynamic symbol entry replay](zip-grace/replay.log)

From the linked distance `Code::set` return, the native code tests the
literal and distance shapes and the end-of-block length. The guard
theorem proves that the reached continuation agrees with
`literals_do` and `distances_do` for all slices under the stated size
and width bounds. It distinguishes the literal rejection and distance
rejection continuations. On acceptance, it derives both valid code
spaces and the sorted distance fields, then proves the native execution
through the table fills to the symbol decoder. The returned literal
metadata, end-of-block byte, backed frames, and decoder input slots
remain premises.
[Native format guard replay](zip-grace/replay.log)

For rejected table shapes, both native continuations set the return
flag to zero and use the same stack-restoration proof as the successful
fill. The decoder reads that flag and reaches its invalid-block
result at `0x41b778`, with failure tag 1 and invalid reason 0.
This proves the decoder's error state from the distance-code return
under the same guard-read and frame premises. The external error return
and cleanup still need to be joined.
[Dynamic table rejection replay](zip-grace/replay.log)

The fixed and dynamic callers now share the checked native symbol
setup. Its certificate checks the incoming bit-reader slot for
the fixed caller at callee SP + 2120 and the dynamic caller at
callee SP + 3888. The common ABI proof checks the actual frame,
saved words, incoming arguments, bit-reader snapshot, and footprint.
The accepted path from the distance `Code::set` return now reaches
the actual first symbol refill choice at `0x41e490` and proves
which branch is selected by the available input bytes. It carries
both native codec tables into either continuation, including their
write permissions. The theorem requires the returned literal fields,
the table and caller frame bounds, the saved input slots, and an
in-range bit-reader cursor. The actual wide and short reads, symbol
loop, output, and complete-header join remain open on this path.
[Shared symbol ABI and dynamic refill replay](zip-grace/replay.log)

With eight readable input bytes at the selected wide refill, the
shared decoder reads and commits the new bit-reader words, then reads
the literal root from the dynamic table. The native lookup returns
the codec's encoded `root_at` entry for the reached reservoir. Both
table representations and permissions are preserved.

The linked entry test reads the symbol's low halfword. When the
symbol is below 512 it copies the entry to the common decoder path at
`0x41e768`. Otherwise it enters the subtable branch at `0x41e70c`.
The proof matches both exits to the codec's direct-or-linked test
and preserves the two native tables. The caller must supply the
loaded root and backed frame. The subtable read and the subsequent
symbol semantics remain to be joined.
[Dynamic literal root and selector replay](zip-grace/replay.log)

The shared launch path reaches the real `decompress::main` entry at
`0x410dd0` after an admitted stack growth. It checks the pinned
`rt_sigaction` instruction and immutable SIGPIPE action bytes, then
matches Linux's installed handler to the shared process setup rule.
It follows the runtime return and linked branch to main. The same
theorem carries the overflow result when the checked stack policy
ends at the pinned trap.
[Main-entry replay](zip-grace/fixture/grace-launch-to-main-replay.log)

The optimizer extension checks 17 additional replacement rows using
the existing propagation and copy rules. The earlier source IDs and
specialized rows are unchanged. The ledger covers 110 of the 635
changed or added rows, with 351 replacement and 174 fresh derivations
still open.
[Optimizer ledger](zip-grace/optimizer/ledger.tsv)

## Dynamic linked literal/length loads and symbol dispatch

The pinned executable's dynamic literal/length lookup checks both direct
root entries and linked subtables. The proof selects the codec entry,
checks its bit count, and follows the native insufficient-bits path or
consumes and dispatches the symbol. It preserves both native Huffman
tables under the stated frame and backing-memory premises. The wide
refill establishes those root-entry facts through `DynamicRootReady`.

The captured optimized MIR requests the same four bytes at
`8192 + (link - 512) * 64 + ((word / 2048) % 16) * 4` from the table base,
with alignment two. `pairs_linked_literal_value` checks the effective
address and the response against the actual starting memory of native
steps at `0x41e70c` through `0x41e768`. The captured assignment writes the
same entry into MIR local 70, and the native load stores the packed entry
at `sp + 224`. The theorem takes the guarded frame, mapped table extent,
word and descriptor slots, and packed row bytes as premises. Existing
lookup composition establishes the native row bytes from the table's
codec contract. The MIR and native count and consumption theorems also
check the associated arithmetic under their documented premises.

The optional short-refill checker establishes the same root-entry facts
through the actual `Bits::fill_last` call and composes the symbol step.
Both kernels replayed 95,822 items and eight named results with no axioms.
The full symbol loop, source and process composition, and universal
thread exclusion remain open.
[Short refill proof](checker/README.md#dynamic-symbols-after-a-short-refill)

## Dynamic byte literals, end markers, and input shortage

From the dynamic root read, an admitted byte literal follows the linked
load, consume, dispatch, native byte write, and next-root preload. The
proof keeps both Huffman tables and relates the native reader transition
to the shared Huffman codec. It requires the backed frame, buffers and
output space, the established table interpretation, and the current
reader's agreement with the input stream. It ends at the next dispatch
handoff at `0x41ef80`.

For symbol 256 with enough bits, the native path returns the advanced
reader and the existing successful end-of-block result to the decoder.
The insufficient-bit branch returns the existing error result. The
proof transports the reached saved-register and return-address facts
through selection and the branch. Separately, a short refill whose
available bits cannot meet a valid Huffman entry's width has already
consumed the final input byte. The full process proof still has to
compose the error and end returns with later decoder behavior. Dynamic
matches, output growth and repeated loop entry remain open.

## Dynamic near backreferences

From the dynamic literal/length root at `0x41e69c`, the proof selects
the length entry, consumes its bits, and reads the native distance table.
It checks the direct root and linked subtable paths, computes the two
numeric fields, validates the history and output bounds, and preloads the
next dynamic literal root.

For distances 1 through 31 and at least 64 bytes of slack after the
copy, the native path calls the existing verified repeat helper and
resumes at `0x41ef80`. The same copy-and-resume lemma serves the existing
fixed-code path. The bytes in the live output prefix agree with the
shared format's `copy_back` on the computed length and distance. The
result also preserves both native tables and packages the exact saved
reservoir, available count, cursor, next root, and updated output end.

The proof takes the reached input and output slots, writable frame and
window, table interpretation, disjoint memory ranges, and valid symbol
and bit bounds as premises. It still needs the shared bit-stream
interpretation of the two numeric fields. The far-copy and short-slack
paths, error paths, successor dispatch, and whole decoder invariant
remain open.

## Dynamic near backreferences and the codec stream

The near-copy theorem now applies the pinned codec's own length and
distance stream lemmas to the two entries selected by native code.
It relates the native numeric values to the input bits, advances the
codec to the exact next bit position, and returns a `Buffered` witness
over the reached machine reservoir and count. The updated output prefix
is the next output in the codec's continuation. The proof uses the
initial stream/reader agreement and the same near-copy backing,
disjointness, and slack premises as the preceding theorem.

The stream transition is independent of the physical copy method.
The far-copy and short-slack loops can reuse it once their native effects
are checked. This does not yet prove continuation through the next
dispatch or the full decoder loop.

## Dynamic backreferences with short output slack

If a match fits in the window and leaves fewer than 64 bytes after its end,
the native copy decision reaches the scalar loop at `0x41ee74`. The
proof follows the cursor initialization, each actual byte load and store,
and the loop exit and result store through the common successful handoff
at `0x41ef80`. A byte is read from the current history, so overlapping
backreferences agree with the original codec's recursive `copy_back`.

The scalar and near paths share their machine-frame transport and their
codec continuation proof. The scalar result preserves the attached
Huffman tables, advances the bit position exactly, and relates the
reached reader and output prefix to the codec. It assumes a live
writable frame and window, disjoint tables, an admitted dynamic table
interpretation, enough input bits, a distance within the output history,
and the stated slack bound. The far padded path, error paths, repeated
dispatch and whole-process composition remain open.

## Padded far backreferences and all successful dynamic match paths

For a distance of at least 32 and at least 64 spare bytes after the
logical match, the native decoder stages two 32-byte transfers per lap.
Each transfer uses the existing checked LDP/STP theorem for the exact
linked instructions. The second transfer reads the window after the
first, so it observes earlier bytes for overlapping distances. The
loop proof follows the native initialization and cursor comparison,
bounds scratch and output writes, and exits at the common successful
continuation. Its logical output ends at the decoded length even when
the final lap writes additional bytes in the reserved slack.

The theorem `decodes_dynamic_match_from_root` combines the scalar, near,
and far cases for in-window dynamic matches. It agrees with the original
codec on the output prefix and bit-reader state at the next dispatch
handoff. It takes the table, bit availability, history, writable window,
and native frame premises recorded in its statement. Output exhaustion,
invalid and truncated matches, repeated dispatch, and the whole-process
contract remain open.

## Dynamic match output exhaustion

The native proof returns to the linked symbols caller with error tag 1
and reason byte 1 when a decoded match with valid history exceeds the
output capacity. It derives the preserved frame pointer, saved return
words, and stack permissions through the linked length, distance, and
capacity checks. The source-side proof applies the existing codec match
transition and output-growth lemma. Whenever the codec has a successful
result from this dispatch, its output is longer than the native window.

The theorem takes the native table, stack, input reservoir, output
position and fixed base table premises in its statement. Error propagation
through the outer decoder, malformed distance paths, and the whole-process
contract remain separate obligations.

## Dynamic match rejection paths

The linked match routine returns to its caller with reason byte 0 for a
reserved or missing distance symbol, a truncated distance field, or a
distance before the start of the output history. The native proof shares
the length computation, saved frame and caller return with the successful
and output-capacity paths. The theorem `handles_dynamic_match_rejection`
applies the original codec's length, distance, and invalid-entry stream
rules and proves codec failure at the same input position.

The theorem requires agreement between 15 bits of the shifted reservoir
and the input, the native table and frame facts in its statement, and
input exhaustion for the truncated distance case. Its return cut is
the symbols caller. The outer decoder still needs to derive these
premises, propagate the result, and compose the repeated symbol and block
loops.

## Dynamic symbol loop edges

The literal and match continuations populate the same native reloop
fields. The checked slow edge restores input and output descriptors and
the saved caller frame, preserves both dynamic tables, and reaches the
next refill decision. The wide refill returns to the same root dispatch
at `0x41e69c`. The short refill uses the checked linked `Bits::fill_last`
call and separately preserves the table and caller frame and returns to
that dispatch. The short proof requires the nested short frame and its
separation from the live tables and input. The eligible alternative
enters the checked fast-call ABI with the same live tables.

These proofs establish the loop boundaries. The outer decoder still
needs to derive the state premises at every iteration, compose the
whole fast body, and propagate termination and errors.

After preparing the pinned source with the main replay, run
`sh replay-short-reloop.sh PREPARED_PR30_SOURCE DECOMPRESS_ELF` in this
bundle. The script uses the archived checker overlay with SHA-256
`892ca5e4009f36e2fa97f451100bf199ab9084eb70750ae226259612c958d63a`.
The audit includes `DynamicShortReloop.reaches_next_short_dynamic_root`.

## Fast direct byte literals

The fast native literal proof now takes the decoded symbol and
width from the encoded table entry. The checked fixed-table
entry points invoke that same proof. The dynamic iteration reads
the native table, checks the refill and fast loop limits, writes
the byte, preloads the next root and returns to the fast loop.

The codec proof connects the actual eight-byte input load to the
shared bit reader, derives that the cached root still matches
after refill, and proves that the native window prefix grows by
the byte specified by the codec. The returned reader shows both
the available bit count and the 11-bit view required for the
next lookup. The codec proof uses the existing Huffman literal
transition and the scalar copy proof now shares its byte-append
lemma.

The theorem starts at the fast loop header with the recorded
ABI, table, stack and input/output buffer premises. The repeated
loop, linked fast lookup, fast matches and exits, and the whole
ELF refinement still need composition.

## Consecutive fast direct literals from the linked call

The fast function setup is shared with the existing no-work proof.
It checks the real frame stores, imported input and output slots,
the saved return context, and the loop bounds. The dynamic proof
follows the linked fast call through this setup and keeps the input,
output window, and the live Huffman tables while the frame is open.

Every direct literal establishes the native state for the next
iteration, including the cached root, bit position, output index,
stack permissions and saved return words. An induction on remaining
output capacity follows any consecutive direct byte literals until
the input or output guard fails, or the next entry needs a different
dispatch. It composes the original codec's byte transitions and
checks that the resulting native output prefix is the same prefix
used by the remaining codec. The result is at the fast loop header
before taking the next branch.

The checked theorem takes the native call, stack-space, live input
and window, and initial reader and table premises. The fast linked
lookup, matches, and actual return from this boundary are separate
proof obligations.

The same pinned ELF passed 18 fresh fixture runs on a GB200 Grace
CPU with Linux 6.12.114+ and 65,536-byte pages, plus two host page
probe checks. The tests used one CPU from
dynamo-gcp-dev-02 job rattle-grace-fixtures-stage210, with no GPU
allocated. The receipt is fixture/grace-fast-prefix-recheck.log.
The commands ran python3 with each archived stdin-grace.py,
stored-growth-grace.py and dynamic-long-distance-grace.py using
the pinned ELF path, followed by probe-spanning-grace.py.

## Fast budget return, linked selection, and process trace

The fast loop now has a checked return for input and output budget
stops after a run of direct literals. The proof takes the actual
limit branch, packs the current reader and output index, and
reuses the fast ABI epilogue to return to the saved caller.
It preserves the output prefix admitted by the shared codec.
A linked root now has a native selection proof from the branch
at 0x420fc8 through the subtable row read and join at 0x421048.
It uses the same subtable index and slot representation as the
slow path. The theorem states the row bytes and readability
premises. The subsequent linked symbol cases and their surrounding
fast loop still need composition.

The native direct-prefix proof from the actual fast call also
lifts to the same Linux process model as the startup and runtime
proofs. Its witness lacks raw thread-creation requests because its
instructions are handled without syscalls. The whole-process
thread exclusion and the complete decompression refinement are
separate open theorems.

## Fast direct and linked literal loop

The fast Huffman lookup now uses the live table ownership proof
for both the cached direct entry and the four-byte linked entry.
It reuses the slow decoder's table slot calculation and the
shared codec lookup theorem. Both cases join the same native
byte store, input reader update and next root preload. The proof
relates the emitted byte and updated input position to the shared
codec and rebuilds the native loop invariant.

The prefix theorem follows consecutive literals through either
lookup path. It stops at the fast loop header when the input
or output budget is exhausted or the decoded entry is outside
the literal range. It takes a live stack, input, window and
dynamic table state, the corresponding padded codec input
view, and the existing fast caller context as premises. Fast
match and end-of-block branches, return to the surrounding
slow loop, and whole-process decompression and thread exclusion
remain open.

## Return from the fast literal run to the slow decoder

The linked call now reaches the repeated literal proof with
either direct or linked entries. The fast loop preserves
memory outside its callee frame and output window and
preserves all permissions. These facts derive the slow
caller's saved input and output descriptors after the fast
return from an input or output budget stop.

The proof checks the actual fast return and slow wrapper
through 0x41e490. It carries the packed reader state, output
prefix admitted by the codec, live table pair and buffer
backing into the slow loop. It takes the caller's stack and
descriptors, the live native tables and buffer memory, and the
codec reader invariant as premises. The return theorem applies
when the fast run exhausts a budget. The fast match and
terminal branches and the complete block and process
refinement remain open.

## Fast end-of-block return

The fast path now proves the end-of-block branch from the
reached fast loop after a run of literals. The proof executes
the budget guards and wide refill, selects the live direct or
linked entry, consumes the end symbol, and checks the native
End packet and both returns. The fast and slow paths share
the final symbols result copy and epilogue. The resulting
state is at the block decoder's return address at 0x419b8c.

The codec theorem agrees on the output prefix, the consumed
end symbol and the reader position. The proof takes the live
fast and symbols stack contexts, the native tables, the
output window and the padded input view as premises. The
fast match and malformed-entry branches, full block loop,
and whole-process decompression and thread exclusion remain
open.

## Reserved fast symbols and distance lookup

A reserved or missing literal/length entry now returns the
malformed-input result through the fast and symbols callers
to the block decoder at 0x419b8c. The shared codec also rejects
the same input at that symbol. Fast End and Error share the
packet copy and epilogue. The fast and slow error paths share
the final symbols error result and return.

For a valid length symbol, the proof follows the fast loop
through the selection of the distance entry at 0x421298. It
checks direct and linked Huffman entries against the live
distance table, exposes the native entry fields, and carries
the consumed reader and live tables across lookup. Both
results assume the stated native frame, caller, input, window
and table facts. Fast numeric fields, distance validity,
copy paths and subsequent symbols still need composition.
The full block and process refinement and universal thread
exclusion remain open.

## Fast match numbers and copy preparation

After the live fast distance lookup, the native proof computes
the length and distance using the existing length and distance
bases, checks the distance against the output history, consumes
the distance bits, and preloads the next literal/length root.
The codec state has the same remaining bits and its next
transition is the corresponding backreference copy. For a
valid match the proof derives a run of 3 through 258 bytes,
a nonzero distance within the history, and at least 64 bytes
of slack beyond the output.

The exact six 32-byte transfers in the fast copy paths now
use the same LDP/STP step theorem as the slow far loop. A
separate guard proof checks the choice between the fast near
helper and far loop. The call, surrounding scratch setup,
output copy composition, and fast loop backedge remain open.
The preparation theorem assumes live backing, the current
tables, the caller context, the base table contents, and a
valid length and distance with enough output budget.

## Repeat-copy backreferences in the fast decoder

For distances 1 through 31 and a run longer than the distance,
the fast match enters the same repeat routine as the slow path.
The proof checks the actual fast call and return, uses the
existing repeat routine proof, and joins the shared fast loop
backedge after restoring the reader and next Huffman entry.
The output agrees with the shared codec's backreference copy.

The result starts with the prepared native match state and
takes the live repeat scratch frame and output window as
premises. The inline single-chunk and far-loop paths and the
composition of successive matches and literals remain open.

## Inline backreferences in the fast decoder

When the run fits within both the distance and 32 bytes, the fast loop
stages one 32-byte chunk on the stack before copying it to the output
window. The native proof shows that the source bytes survive staging,
that the padded store stays within the window, and that the output end
advances only by the logical run. It uses the existing match-history
contract to prove the output prefix and returns to the fast loop header
with the next reader words and Huffman entry.

The theorem starts from the prepared match with the stated frame and
window premises. The fast far loop, the two fast distance errors, and
the theorem for successive mixed symbol iterations remain open.

## Malformed distances in the fast decoder

For a reached, eligible fast iteration, the shared match-field proof
gets the length and distance entries from the live tables. A reserved
distance entry goes directly to a malformed-input reply. A valid
distance with insufficient output history checks the native distance
calculation before taking the other malformed-input branch.

Both native branches write reason zero and use the same checked
fast packet and restored caller frame as the reserved literal/length
case. The proof reaches the block decoder's error return at 0x419b8c
and agrees with the codec's rejection. The reached fast-loop,
caller-frame, table and base-array premises remain explicit.

## Far backreferences in the fast decoder

The slow and fast padded loops use one proof of progress, termination,
write bounds and agreement with the codec output. Each layout supplies
its exact register assignments, stack slots, and checked 64-byte
iteration. The iteration reads the second 32-byte chunk after the first
store, so an overlapping match observes the bytes it just produced.

The fast proof follows the distance split, the loop and the result
store, then reaches the next fast-loop instruction with the computed
output end, reader words and live next-entry value. The run initially
has the prepared match state and a backed output window. Reconstructing
the full fast-loop invariant after arbitrary literals and matches
remains a separate obligation.

## Mixed symbols in the dynamic fast decoder

A successful match now reestablishes the full fast-loop invariant. The
three native copy paths supply the common proof with exact reader words,
register restoration, the decoded output, and the memory effects. The
same invariant supports direct and linked literal entries. It accounts
for the 768-byte nested repeat frame and preserves the live Huffman
tables, input, next root and caller cells.

The mixed prefix theorem follows any finite sequence of native literals
and successful matches until an input or output budget is exhausted,
an end-of-block symbol is reached, or the next symbol is malformed.
Successful iterations grow the output and the proof terminates using
the remaining output capacity. The codec composition covers every
advance from the admitted loop entry to the reached stopping state.

The theorem takes the live fast-loop state, the repeat stack backing and
guard, input, table and window separation, and the linked base arrays as
premises. The stop witness is intended for the checked error, end, and
slow-handoff continuations. Their complete composition with the block
and process loops remains open.

## The linked dynamic fast branch and its continuations

Starting at the wrapper's reached More branch, the proof follows the
actual fast call. It derives preservation of the saved input and output
descriptors, transports the guard and stack backing, and preserves the
live tables and buffer bytes across the call. The existing fast-frame
setup supplies the mixed-loop invariant at the first symbol.

The mixed-loop stop witness selects the existing native continuation.
A budget stop returns to the slow refill header. End-of-block returns
the codec's output and reader to the block decoder. A reserved
literal/length code, reserved distance, or invalid output-history
distance returns the malformed-input result to the same caller.

The theorem takes a reached More state and its memory, reader, ABI,
stack and table premises. The continuation is available for an
induction over the entire symbols loop. That induction and the block
and process composition are still open.

## The slow refill selected after fast budget exhaustion

The linked fast branch now follows a budget return through the native
wide-or-short refill decision. The existing slow edge and the fast
return use the same checked gate. The proof carries the logical reader
position and buffer, the saved symbols caller frame, the live Huffman
tables, and the input and window backing through the gate. Its
memory-preservation proof keeps the previously checked codec prefix.
End and malformed-input outcomes still reach the block caller directly.

The theorem starts at a reached More branch with the recorded native
frame, table and buffer facts. Both selected refill sites still need
to feed the same complete symbols loop theorem.

## A common decoded reader after either slow refill

The wide and short reads now give the symbols decoder the same live
table, ABI frame, input and output state at its native root lookup.
The native short read uses the existing fill-last proof specialized
to the symbols caller's reader and result slots. Both proofs check the
stream position and buffered lookahead, and the short read proves
that an unavailable symbol of at most 56 bits is truly at EOF.

The integrated replay checks the linked short and wide reads together.
The archival isolated short replay still uses the prepared Stage225
project, before the shared fill-last modules entered the integrated
closure. Both replays use the same fixed ELF. The normal reproduction
procedure for the common reader is the integrated replay.

The fast budget continuation can now execute either selected refill.
It carries the accumulated codec prefix across the actual unchanged
output window and reaches the root lookup with the full reader
invariant. This proof takes reached frame and buffer premises.
The repeated slow and fast symbol loop and whole program remain open.

## Slow dynamic end and malformed main entries

After either linked refill, the native slow Huffman dispatch now returns
end-of-block with the codec's unread suffix, exact returned reader fields and
unchanged decoded output. It reuses the shared end-of-block theorem for the
codec and the linked symbols return convention.

The native short-count return is tied to true EOF. The shared codec rejects
a truncated literal, end marker, or match length field at the same bit
position. A separate result follows the actual reserved-or-missing main
entry to reason byte 0 and checks codec rejection.

These results take the reached caller state, table backing and buffered
reader facts from the common refill contract. Composition of successful slow literal and
match continuations into a repeated symbols loop is open, as is end-to-end composition.

## A slow literal reaches the next symbols lookup

The native byte store and next-root preload now produce a common state for
the symbols wrapper's More result. The proof carries the decoded output
prefix, bit position, padded lookahead, saved caller frame, live tables, and
input and output backing. It checks which native stack bytes can change
and that the rest of the window is preserved.

When the native wrapper selects the slow backedge, the same More state
takes either the wide read or the linked short refill back to the next root
lookup. The composed result advances the codec by one literal and
reestablishes the invariant at the next lookup. The slow-backedge and
short-stack backing premises are part of the theorem. Integrating the
successful match path and the fast-call edge with this state and proving
iteration to a terminal result remain open.

## Slow literal output-capacity return

When the output end equals capacity, the native comparison branches before
the byte store and returns reason byte 1 to the saved decoder caller. The
proof checks that the successful codec continuation from the same Huffman
entry would have an output strictly longer than capacity. It reuses the
shared symbols return code and the codec's output-prefix theorem. The
refilled reader, live tables, and caller frame are explicit premises.

## A slow match reaches the next symbols lookup

The scalar, near and far copies now return the same More state as a
successful literal. Each path carries the saved caller frame and the
unchanged input and table backing. One common write boundary covers the
copy's output window, its stack locals and the near helper's scratch.
The proof reuses the native copy lemmas and the existing codec transition.

The composed backedge follows the native wrapper from the copy through
either refill and checks the next root lookup. It preserves the logical
stream and output prefix. It takes a reached frame, live tables, a valid
in-window match, and bounds keeping the input and tables below the copy
scratch. It also takes the existing slow-backedge and refill premises.
The dispatch and repeated-loop theorems still need composition.

## One dispatch for all slow dynamic symbols

A single theorem starts at the linked Huffman root after either refill.
It proves a transition to a successful literal or match with strict bit
progress, an end-of-block return, malformed input, or an output-capacity
return. The checks use the actual table lookups, reader count, output end,
and distance and length values. When the bits run out, the reader
invariant supplies the codec's EOF fact. The result shares one More state
and write footprint across literal and match paths.

The theorem takes the reached reader, live tables, caller frame, and match
scratch backing as premises. It covers one dispatch. Connecting More to
the slow and fast iterations, preserving their backing invariants, and
composing the block and process proofs remain open.

## The fast call returns to the common reader or block caller

The same More state used by the slow wrapper now starts a checked fast
call when at least eight input bytes and 322 bytes of output capacity
make the native wrapper choose that path. The proof composes the linked
fast body with either its End or malformed return, or its budget return
through the selected refill back to the common reader. The codec
relation starts at the original More state.

The proof derives the short refill's scratch backing from the fast call's
stack and its bounds. The call, the fast loop, and the budget-return gate
preserve the stack position, guard and memory permissions used for this
derivation. Fast backing, table lengths and the reached More state remain
premises. A repeated symbols theorem still needs to keep those premises
across every reentry and compose with the outer decoder.

## A complete native symbols iteration

One theorem starts at the common refilled dynamic lookup. It dispatches
the native symbol and follows the linked wrapper on a successful literal
or match. Both the slow and fast wrapper choices lead either to the next
refilled lookup or to an actual return to the block caller. Any continuing
iteration strictly advances the bit position and preserves the codec
continuation. The terminal cases check end of block, malformed input,
and insufficient output capacity.

This iteration takes the reached state and the backing appropriate to
the selected wrapper branch. The ongoing induction must prove that
each continuing iteration preserves the caller, input, output, and stack
premises needed for the next one. The block and process proofs can then
reuse the loop result.

## The native dynamic symbols loop under the shared return context

From a reached dynamic Huffman lookup, induction on remaining input bits
follows any number of linked slow and fast iterations. The result is a
checked return to the block caller. End of block carries the returned
reader, decoded output prefix, and codec result. Malformed input agrees
with codec rejection. For output exhaustion, any successful codec result
would exceed the current capacity.

The induction preserves the caller frame, tables, input bytes, output
window, stack guard, scratch permissions, and read-only numeric bases
needed by the next iteration. It requires these backing facts and
the initial refilled state. The proof also replays with an empty host
transition relation, so its constructed trace from that state to the
caller performs no host calls. This supplies a local no-syscall proof
for the loop.

The terminal proof still uses the shared fixed-Huffman return layout.
Its context requires return address `0x419b8c` and a result at caller
`sp + 888`. The linked dynamic call instead sets `0x41b0fc` and caller
`sp + 2304`. The repeated-symbol theorem requires the former premise.
Generalizing the shared epilogue and result-copy proofs is needed to
apply the theorem to the actual dynamic caller.

Remaining work includes establishing the loop premises from the actual
block caller, reusing the result for the block and process proofs, and
ruling out thread-creation attempts over the complete admitted execution.

## Shared native result copy and epilogue for both symbols callers

The native proof now takes the linked call site as a parameter. One
result-copy theorem checks the native 40-byte End and Err payload copies
for both sites. The same epilogue proof restores the saved registers and
returns either to the fixed caller at 0x419b8c with result at sp + 888 or
to the dynamic caller at 0x41b0fc with result at sp + 2304. The existing
fixed caller checks use these shared proofs.

The dynamic call and its checked prologue establish the corresponding
return context when given the caller's writable stack bound. The
published loop still instantiates the fixed return context. Specializing
the loop's terminal branches and connecting the actual dynamic entry to
the first refill remain explicit proof steps.

## Terminal branches share the call-site ABI

The linked slow End and Error branches and fast End and Error replies
now use the common symbols result copy and epilogue for either caller.
One call-site argument chooses the result buffer and the return address.
The fixed-layout lemmas specialize the same implementations. The complete
iteration and loop still need to use the appropriate call-site argument
from the invocation.

### Dynamic symbols from the linked call

The symbols loop now uses the same return proof for both linked callers. The dynamic call enters at `0x41e3e0`, reaches either initial refill, and carries its saved return address `0x41b0fc` and its result slot at caller `sp + 2304` through the repeated fast and slow paths. The loop returns the existing codec outcome and the matching native result. The replay checks a trace with no host calls from this entry to the caller.

The accepted native table fills now compose with that actual call. The proof obtains the literal/length and distance table witnesses from the executed constructors, preserves the live input and output backing, and uses those witnesses in the loop. This theorem starts with the state at the accepted constructor call and the established code lengths, bit-reader state, and frame and buffer backing. It covers end of block, codec rejection, and insufficient output capacity from that state. The native block dispatcher still needs to establish these premises from the dynamic header and consume the returned result.

The integrated receipt records 228 distinct audited results with no axioms. Both AnTT kernels replay against the same fixed ELF hash listed above. The existing standalone short-refill and mixed Linux receipts are preserved.

### Accepted and rejected table guards at the native code return

One theorem now starts at the linked distance `Code::set` return with both native code measurements. It checks the literal/length and distance format guards against the codec decisions. The accepted branch runs the native table fills and linked symbols loop. A rejected table reaches the decoder's invalid-block branch at `0x41b778`. The guard instructions preserve memory, the live stack and reader backing, and the output window that relates the loop result to the starting state. The same composed trace can run with an empty host-call relation.

The premises include the measured code lengths and caller frame, saved reader slots, and bounds and backing for the input and output. The dynamic header before the code return still needs to establish those premises. The outer block dispatcher still needs to consume a successful or failed symbols reply. This proof covers the guard-through-symbols span for the pinned ELF.

The integrated replay audits 231 distinct results with no axioms in both AnTT kernels. The standalone short-refill and mixed Linux receipts still apply to the same ELF hash.

### The dynamic caller consumes the symbols result

The two linked callers now share the proofs for selecting and consuming End and Err. Their native code and temporary stack slots are checked at each call site. End rejoins the common commit at `0x41b240`, restores the reader and output words, and passes the final-block decision. The proof carries the resulting reader and output to either the next block or the trailer path, with the output window preserved. Invalid input and exhausted capacity both reach the shared decoder error branch at `0x41b778`, with their distinct reason values and codec conditions preserved.

This theorem starts at the real symbols return with its checked native result and takes the reached caller frame, the final bit in the saved header word, and the window below the stack as premises. It has a trace that requires no host calls over that interval. Discharging these reached-state premises and composing stored, fixed, and dynamic blocks with the trailer and runtime remains open.

The complete integrated closure replays 237 named results without axioms. The fixture bytes and the standalone short-refill and mixed Linux replay receipts remain the same.

### Native dynamic block after the distance code return

One checked native execution now joins the guard, table fills, symbols loop, caller reply, and block decision from the linked distance `Code::set` return. Malformed tables and malformed symbols reach the actual error branch. The successful symbols reply reaches the native next-block or trailer branch, selected by the live saved final bit. Exhausted window capacity reaches the shared error branch with its reason value and codec capacity condition.

The caller stack backing at the symbols return follows from the saved stack pointer and the absence of any permission change along the checked host-free trace. The latter is a reusable consequence of the AArch64 instruction model's permission theorem. The starting decoder frame, measured codes, reader and buffer backing still have to come from the preceding native header. A whole-stream theorem must relate the saved final bit to that header, carry the remaining runtime state across every branch, and close the launch-to-exit and thread-exclusion obligations.

The integrated replay audits 239 distinct results with no axioms in both AnTT kernels for the same ELF.

### Both decoded alphabets from the native histogram

The same theorem now starts with a completed native length histogram and checks all 15 cumulative bins, the sorted-code capacity branch, and the appropriate linked `Code::set` return for the literal/length or distance alphabet. It derives that the cumulative writes leave the copied lengths and stored count intact. The sort and return use the existing codec measurements, canonical-code proofs, and saved-register checks.

This theorem takes the completed histogram, copied bytes and count, reverse-table backing, and saved frame as premises. Earlier header and copy code still needs to establish those facts at each call. The previous proof uses the reached distance-code return to run the native table guards, fills, symbols loop, and block dispatch.

The integrated replay audits 241 distinct results with no axioms in both AnTT kernels for the same ELF.

### A decoded alphabet constructor from the actual Code::set call

The complete native constructor now starts at `0x41f4c8` and checks copying the caller's decoded alphabet, listing symbols, the histogram, the cumulative bins, the sorted-code capacity decision, and the appropriate linked return. The same proof handles the literal/length and distance alphabets. It carries the saved frame and code lengths through the shared instructions and derives permissions and unchanged memory outside the callee frame and output object.

The admitted entry includes the frame, readable source bytes and their bounds, backed code storage and the linked argument values. The caller still has to derive this entry evidence twice from the dynamic header, preserve the first constructor's measurements across the second call, and supply both results and the reader to the already-checked table guards and symbols loop.

The integrated replay audits 244 distinct results with no axioms in both AnTT kernels on the same pinned ELF.

### From the first decoded alphabet call through the native block

The linked literal/length call now returns to the actual distance call, using the saved slice address, length and object pointer from the reached frame. The distance call preserves the first object's measured and sorted fields. The composed trace carries the caller's saved reader, buffer backing, and object permissions into the native table guards and symbols decoder. It reaches the next-block or trailer branch on End and the shared error branch on malformed input or insufficient output capacity.

The proof starts at the first linked `Code::set` entry and checks the native span without host calls. Its premises include decoded length lists and readable slices, the live stack and table object, the original payload and window backing, and the reader's relationship to the input. The preceding dynamic-header proof still needs to supply those premises and connect the saved final bit to that header.

The integrated replay audits 248 distinct results with no axioms in both AnTT kernels on the pinned ELF.

### From the accepted HCLEN fill into the dynamic block

The native HCLEN length reader now composes with both decoded alphabets and the dynamic block. The existing codec proof supplies the widths and counts of the decoded letters, and the linked handoff supplies the real argument slots and the bit reader's position. On a successful read the checked trace runs both `Code::set` calls, format guards and table fills, then the linked symbols loop and its enclosing block dispatch. Malformed length sequences reach the actual early error branch at `0x41b000`. The whole span has a checked trace with no host calls.

The proof takes the accepted HCLEN fill entry and its backed reader. It also takes a premise that any reached literal constructor entry from the length reader has the decoder frame, table storage, and input and output backing stated by `HclenBlockMemory`. Establishing that premise from the earlier dynamic header and allocator is still open. The repeated block loop, trailer and runtime composition, and universal thread exclusion also remain open.

Both AnTT kernels replay 253 distinct audited results with no axioms on the same ELF.

### Reached HCLEN frame and code slice backing

The linked HCLEN handoff now supplies the native alphabet constructor's caller frame, saved registers and return address. The proof combines the live frame above the decoder's stack pointer with the reserved table-call frame below it. The next table-fill frame follows from the deeper code constructor reservation. The copy permissions follow from the reached stack reservation and the writable code objects.

The host-free HCLEN-to-block theorem now takes the smaller `ReachedHclenBacking` premise. The decoder's lower stack reservation, allocated table object and read-only constants, and live input and output backing must still be derived at the reached state by the preceding native proof. The saved final bit also still needs to be related to the enclosing codec stream. This checkpoint leaves the whole-stream and Linux process obligations open.

The integrated replay audits 258 distinct results with no axioms in both AnTT kernels on the pinned ELF.

### The decoder stack reserve reaches the alphabet constructor

The native HCLEN handoff retains the reached stack pointer and guard from the actual length loop. The literal/length constructor entry is 272 bytes below the initial decoder frame. The existing guarded `ColdRootReserve` and preservation of permissions on the host-free prefix establish the 1,504-byte nested constructor reservation there. The composed block proof passes the derived reservation to the reached-entry backing proof.

This result admits the guarded reserve at the accepted HCLEN fill. Further obligations include deriving that reserve at general dynamic-block entries, carrying the allocated table object and live input and output resources to the constructor, and joining every block and trailer path to Linux exit with universal thread exclusion.

The CPU prefix theorem also checks that every execution from the same state, up to the length of a checked host-free trace, excludes host calls. It uses the existing uniqueness proof for a fetched ordinary instruction. Applying that result to every admitted program path still requires the complete process composition.

The integrated replay audits 262 distinct results with no axioms in both AnTT kernels on the pinned ELF.

## Linked HCLEN code construction

The dynamic-block proof now follows the native code-length alphabet from the completed
three-bit width loop through the linked `Code::set` call and back to its caller. AnTT
checks both outcomes. A complete code reaches the table-fill call, while a rejected code
reaches the header-failure tag. The proof preserves the caller's literal and distance
counts, bit reservoir, bit count and cursor across the native constructor. The histogram
uses the same frame-preservation lemma as the literal and distance constructors.

This theorem takes the reached width-loop state, stack reservation, writable code object,
and code-width bounds as premises. The full dynamic-block path still needs to derive
those premises from the earlier block header and allocation, then pass the resulting
input and output backing to the decoder continuation. Block-stream composition,
cleanup, and whole-process thread exclusion remain open. The executable and the 18
Grace fixture results are unchanged.

## Native HCLEN widths and the short-refill ABI

The reached HCLEN loop now supplies the width bounds to `Code::set`. The native
array begins with zero widths and an indexed step writes a value modulo eight.
AnTT carries the bound through the loop guard and the wide refill, and the
constructor consumes that invariant directly.

The short route from `0x41a404` reaches the existing `Bits::fill_last` helper
at `0x41c554`. The caller passes the reader at SP+1360 and receives the result
at SP+1384. The return at `0x41a5e0` copies the result to the common join at
`0x41a604`. These are checked native ABI boundaries. Connecting the helper's
machine-code proof at this call site and proving the short-input exhaustion
branch remain open, along with the earlier runtime and whole-process obligations.

## Short HCLEN width refill through the linked helper

The native short branch calls the linked `Bits::fill_last` at `0x41c554`. The
proof checks the reader copy at callee SP+1664 and the result writes at SP+1688.
The prologue, seven-byte scratch zeroing, padded input copy, byte packing and
reader update reuse the same checked helper steps as the other refill callers.

The common width decision now uses the reached short reader. With three bits
available it gives the native loop a buffered width and the next cursor. At
exhaustion it reaches the header-failure tag at `0x41b06c` and proves that the
codec cannot read another width. These statements take the reached readable
suffix and stack reservation as premises. The full width-loop induction still
needs to derive those premises for each refill and pass the completed header
to the constructor. Runtime, whole-stream and process-wide thread obligations
remain open.

## Complete HCLEN width loop and constructor

From the native header state at `0x41a388`, the proof runs initialization and
all HCLEN widths. It derives each refill from the reached cursor and readable
wire allocation, taking the linked wide or short branch. The induction
carries the reader position, three-bit bound, and saved caller state. On
success it passes the actual native width array into `Code::set` and carries
the literal and distance counts and the saved reader to the table-fill call.
It also checks that exhausted widths or an incomplete canonical code reach
the header-failure tag and agree with the existing codec.

The statement starts after the 14 count-field bits have been read. It assumes
the reached wire allocation, stack reserve and writable code object. Joining
those facts to the earlier block tag and allocator, and joining the table-fill
call to the later stream and process proof, remain open.

## Dynamic-header counts through the HCLEN constructor

The linked trace now starts at the buffered header at `0x41a2a4`. It reads
the literal/length, distance and HCLEN counts, advances the reader by 14
bits, and carries the resulting frame, wire and object facts into the HCLEN
width loop and `Code::set`. The result relates the parser transition to
`header` in the existing codec and preserves its success and failure
outcomes for width construction.

The theorem assumes the entry reader contains at least 14 bits and the
literal/length and distance counts are within the format bounds. It also
needs the reached backing for the reader, stack and writable code object.
The initial native refill and the out-of-range count branches still need
to be joined. The complete decoder loop and process conclusion remain open.

## Initial wide dynamic-header refill

From the native reader state at `0x41a0b8`, the proof follows the linked
branch to the first wide load when at least eight bytes remain, combines those
bytes with the current reservoir, and establishes the buffered reader at
`0x41a2a4` with at least 56 bits. It preserves the stack, wire and table
backing used by the count-field theorem. A combined trace checks both count
rejections through the codec's failure result and the failure tag in the
ELF. In-range counts continue into the HCLEN width loop and constructor.

The native eight-byte reader is present at two addresses in the ELF. The
proof checks equality of the actual encoded instructions and replays the
same counted execution at the earlier address. The replay lemma requires
matching loaded code, aligned instruction addresses, and a checked read-only
instruction subset with no PC-relative effects. Each copied step preserves
memory and advances the program counter by four bytes.

A separate trace stages an already allocated, non-null table and its scratch
slots. The linked test for fewer than eight bytes reaches the short helper
call site at `0x41a254`. The caller argument setup and result-slot copy
are checked. Joining them through the callee's stack layout and deriving
the initial backing from the allocator path remain open.

## Initial short refill and complete count decision

From the reached dynamic-header reader at `0x41a0b8`, the proof takes either
the wide load or the native short call based on the number of unread bytes.
The short call uses the same checked callee as the HCLEN width loop. The two
caller layouts specify the reader slot, result slot and saved return address.
The callee's scratch initialization, buffer arithmetic, and return proof
are shared. The initial caller receives the checked result at `0x41a2a4`.

When the refill provides fewer than 14 header bits, the proof derives that the
reader is at the end of the wire and relates the native zero failure tag to
the codec running out of bits in one of its three count reads. Out-of-range
counts agree with the codec's failure result. In-range counts reach the
HCLEN code constructor and its existing success and failure states.

The native table-cache dispatch now follows both the cached path into
staging and the miss into the actual allocation call. The header theorem
assumes the reached wire, caller stack and writable code backing, and the
saved reader at the initial short-call slot. Those premises still need to
be derived across the earlier block dispatch and allocator return. Passing
the reached code construction into the downstream table-fill and process
proof remains open.

## Dynamic table cache hit and constructor return

The cache-hit trace now starts at the decoded native block type at
`0x4193c0`. It follows the linked dispatch and table staging, derives both
saved copies of the buffered reader, and runs the dynamic-header theorem.
It assumes the non-null cached table, its existing writable backing, the
parsed reader position, and the reached wire and stack.

The constructor-return trace starts at `0x419d78`, with the returned non-null
table in the actual result register and the old holder still empty. It
checks installing the new table and stages the same header backing. Both
paths use the same frame-preservation and reader lemmas. The process
projection proves no clone attempts in these pure header traces.

The cache-miss branch into the constructor and the return-to-header path
are checked on either side of the allocator. The intervening allocator
execution still needs to establish the returned backing from the reached
allocator state. The completed header also needs to pass its frame and
table into the remaining block, stream and runtime proof.

## HCLEN constructor handoff into the length decoder

The HCLEN width proof now carries its bounded width array, saved input
registers and reader, and the caller's memory footprint through the linked
constructor to the fill call. The handoff derives the reader and stack
arguments, read permissions, and exact bytes for the downstream HCLEN
length loop. The native loop then either reaches the literal-code constructor
with the decoded lengths or rejects the length stream.

The statement assumes the reached writable table allocation, its separation
from the wire and stack, and the HCLEN constants before the width loop.
The remaining work is to connect those allocation facts to the reached
allocator, carry the resulting literal and distance codes through the block
and stream, and close the process and cleanup proof.

## Compose the dynamic refill, header and block

Starting at the first dynamic refill test at `0x41a0b8`, the composition
selects the linked wide or short path. It carries the table, constants and
wire conditions across the refill and saved count fields. With enough bits
it reads the dynamic header, runs the code-length table and length decoder,
and reaches the linked literal and distance table and symbol code.
Truncated headers, out-of-range counts and an incomplete HCLEN code reach the
checked failure path.

After the length loop, success still takes a proof of input, output, table and
stack backing at the reached literal-code entry. The theorem passes its
actual framed trace and decoded lengths to that obligation. It also requires
the backing of the table allocation and saved reader at its initial entry.
The runtime composition must derive these facts before it can use the block
result in a whole-process theorem.

## Guarded literal-code call and dynamic table constructor entry

The checked cache-miss path now runs the shared native table constructor
prologue from the dynamic block dispatch. It executes the call into the first
builder and proves the saved link points back to the dynamic decoder at
`0x419d78`. The allocator body still needs to return the reached table
backing to that location.

After HCLEN lengths, the proof derives the literal-code call's subframe from
the actual caller reservation and the linked stack transition. It also
carries the caller's table, wire, output and decoder argument resources
through the real call and prologue. The fixture-specific cold replay uses the
same stack rule through its existing wrapper. This reduces the downstream
block premise to the caller resources at the length-loop exit and the
guarded reservation before the call. Deriving those caller resources in the
full decoder path is open.

## Shared linked table construction and allocation

The two decoder cache misses now share one proof of the linked table
constructor. Each call site supplies its own return address and stack
write footprint. The common proof uses the captured `Table::new`
denotation for both builder calls and keeps the first table while building
the second. The old fixed-block theorem and the new dynamic-block theorem
use the same checked constructor body.

The dynamic miss at `0x419d14` now also uses the same allocator proof as
the fixed miss for a first-use Linux allocation with one alignment retry.
The checked process trace copies the encoded tables onto the heap and
returns to `0x419d78` with the decoder stack restored. This path takes the
empty allocator state and each admitted mmap choice from the existing
runtime theorem. Carrying the resulting memory, reader and table backing
into post-allocation dynamic header decoding remains open, as do the other
allocator routes needed by the complete decompressor.

## Dynamic heap return to the native header

The verified constructor return now supplies the caller stack and saved
header fields, the empty table holder and the input pointer. It also
supplies the writable code object in the actual allocated block and
the HCLEN subframe within the constructor stack reservation. The fixed
and dynamic paths reuse the same caller-frame and reverse-table lemmas.

Starting from that return, the proof runs the cache install and the
linked reader setup to the first dynamic header refill at `0x41a0b8`.
The heap-return result comes from the existing allocator proof. The
wire bytes, their extent and separation, the ELF read-only data and the
guard bound are still premises at the allocator return. The full process
proof must carry them from the reached pre-allocation state, cover other
allocator routes, and compose the reader with the remaining block,
stream and cleanup proofs.

## Carry the dynamic block caller through the length loop

The HCLEN fill and the wide and short length iterations now prove they
preserve the table cache holder and the saved caller arguments. The
successful length loop carries the input bytes, output capacity and
locations, code-table memory, read-only constants and guarded stack
permissions into the literal-code call. The same proof covers length
rejection with the existing codec failure result.

The block theorem now takes the live caller backing at the reached fill
entry and derives the resources at the length-loop exit itself. The
proof from the first dynamic header refill still needs to carry those
resources through the header stages into the fill entry. The allocator
and stream-level premises recorded above also remain open.

## Carry the dynamic block frame from the first refill

The dynamic block now carries the same caller backing through either
native refill, the header counts, the width loop and constructor, and
the length loop. Each stage supplies a checked frame effect. The common
transfer lemma uses it to retain the saved arguments, table holder, wire
bytes, code and output backing, read-only tables and guarded stack.
The native decoder proof then runs from the first refill test to the
block outcome without a callback supplying resources at a later state.
Header and length rejection still use the existing codec failure results.

The theorem takes its initial frame and buffer resources at the first
refill test. The allocator return establishes some of this backing
through the checked installation path. The remaining work includes
deriving the rest of the input, output and read-only memory resources
from earlier reached states, covering the remaining allocator cases,
and composing the whole stream and cleanup with thread exclusion.

## Dynamic block codec result

The linked dynamic block now produces the existing `Deflate.dynamic`
codec result. Successful decoding proves the returned output prefix,
remaining bits, cursor, buffered word and count, and native block
decision. Malformed input, including invalid tables, gives codec failure.
The native capacity error implies that every successful codec result
would exceed the output window.

The codec theorem uses the output prefix present at the reached
literal-code entry. For rejected headers the output prefix is irrelevant.
Connecting the successful path's prefix to the original block-entry
prefix, carrying the initial resources from the real allocator and
caller states, and composing complete stream and process outcomes remain
open.

## Dynamic block from the original output prefix

The dynamic block now checks the existing codec against the output
prefix in memory at the first native refill. The refill, count and
width paths, length loop and literal-code call each preserve the
output window. The block proof carries that evidence into the symbol
decoder. The codec theorem therefore uses the actual starting prefix
from the block's initial machine state and relates the returned
reader and output to `Deflate.dynamic`.

The theorem takes the live frame, table and I/O backing at the first
refill. It ends at the decoder's block decision or error. The
launch-to-exit theorem still needs initial backing from the full
allocator and decoder entry, stream composition, and cleanup and
thread exclusion for the whole process.

## Compose a dynamic block with the stream codec

The successful block result now exposes the native saved final flag.
A shared codec equation consumes the three-bit block header and steps
the recursive DEFLATE stream using the block result. For dynamic
blocks it gives the correct final result or recursive continuation,
and malformed input gives stream failure. The native-to-stream
handoff takes preservation of the saved header word as a premise.
The general codec equation can also be used for other block types.

A process proof must still derive preservation of the saved final bit
at the native decision, recover the loop invariant at the next block
header, and compose all reachable block, allocator and cleanup paths.

## Preserve the native final bit into the literal-code call

The native refill, header counts, HCLEN widths, length reader and
literal-code call now carry the saved three-bit block header along
with the output window. The saved slot changes from caller offset
440 to callee offset 712 at the literal-code entry. The checked
memory relation equates the entire word at these slots.

The stream proof needs that word at the final native block decision.
Code return, table fills and the symbols loop still need to carry
this slot from the reached literal-code entry through that decision.

## Preserve the saved header through the early symbol reads

Both native code slices preserve the saved block header. The table
fill and call effects carry that word into the symbols routine.
Both first-refill paths in the symbols routine keep the caller's
saved word while initializing the bit reader. The proof exposes the
word at offset 2088 in the reached symbols frame.

The symbol loop and the final symbols return still need to carry
this word to the actual native block decision.

The slow symbol-loop backedge combines the same caller-cell guarantee
with the reloop footprint. The replay applies these changes after the
historical patches that define the original symbol-call effects.

## Connect the saved header to the actual dynamic block decision

The shared symbol-call context now remembers the original three-bit
header alongside the saved registers and result pointer. Native
refills, matches, symbol-loop backedges and successful returns carry
the context. The fixed and dynamic callers use the same return
context. The proof relates the returned header word to the first
dynamic refill through HCLEN, both code calls and the table fills, so
the actual native decision uses the original saved final bit on the
successful dynamic route.

The result still starts at the first dynamic refill with the admitted
live block backing. Full stream composition must recover that
backing from actual earlier states and carry reader, tables and
output to the next block or to the final stream result. The complete
allocator, cleanup and single-threaded process claims remain open.

## Relate one linked dynamic block to the shared stream decoder

Given the reached native record of the original parsed header, the
linked dynamic decoder agrees with the shared stream decoder for a
success or a malformed-input result. On success, the same final bit
selects either the existing output or the recursive decoder on the
advanced reader and output prefix. The capacity outcome retains its
block codec bound. It has no stream result equation in this theorem.

Cache hits and allocator returns preserve the parsed header contract
into the first refill. The linked stream step still takes the reader,
window, table and stack backing at that refill. Deriving those
resources from reached caller states and composing the recursive
stream, cleanup and process-wide thread proofs remain open.

## Derive dynamic block caller backing from guarded memory

The symbol decoder derives its native frame, fixed-size scratch
regions, and slow and fast refill backing from a single guarded
3,984-byte reservation. The linked dynamic block now takes the
admitted disjoint input, table and output extents, saved caller
arguments and linked read-only cells. It derives the caller backing
that the codec-to-stream step uses. The existing fixed table facts
provide the base and extra-bit lookups.

The result starts at the first dynamic refill. The process proof
still needs to establish those memory extents and saved arguments
along the cache-hit and allocator paths, and compose all blocks,
cleanup and thread exclusion.

## Check the dynamic cache hit through one stream step

From the decoded block dispatch with a live cached table, the native
path carries the stack reservation, reader, saved arguments and
original output window into the dynamic refill. The HCLEN fill
derives its base and extra-bit data from the checked read-only ELF
cells and its backing from the admitted heap and input extents.
The block proof then invokes the same shared stream step.

The cache-hit theorem takes the reached block header, writable window
and table, nonoverlapping memory ranges, linked cells and guarded
stack at dispatch. The cache miss across the allocator and the
recursive stream, cleanup and whole-process thread proofs remain open.

## Continue from the linked dynamic allocator return

The checked path restores the original saved header and caller
arguments, installs the heap table, and derives the guard, table
permissions, and input and output extents for the dynamic stream
step. The constructor's checked return and the cache-install
trace preserve the required read-only ELF cells. The checked
output still agrees byte by byte with the window at the allocator
return before decoding starts.

This begins at the linked constructor return. The allocator path
still has to establish the required wire, output window, and
guard facts at that return. The recursive stream, cleanup, and
process-wide thread exclusion are separate open parts of the
fixed ELF goal.

## Check process behavior during one dynamic block

Both refill routes carry the actual running status on length-reader
rejection. The block theorem now lifts success, malformed input,
and insufficient output to a single-thread Linux process trace with
no clone attempts. It can append to an already checked process
prefix or lift a preceding host-free dispatch. Every native CPU
prefix up to the checked block trace length remains host-free.

This covers the block and its host-free dispatch under the recorded
entry assumptions. Whole-process exclusion still needs the reachable
allocator choices, all loop iterations, terminal paths, and cleanup.

## Follow a successful nonfinal block to the next wide header

The successful symbol return records the bounds on buffered bits
and produced output. For a nonfinal dynamic block the actual
committed reader selects the next refill route. With eight bytes
available, the linked wide route reads and parses the next header
at the codec's returned bit position. The proof verifies the new
cursor bound, preservation of the output window and committed
output length, and the codec result of the preceding block.
The header proof shares the same wide refill with fixed and stored
blocks.

The short route records the exact reader and remaining-byte bound.
It still needs a complete linked header read and rejection proof
from that state. Both routes take the documented stack and input
backing at the native loop edge. Recursive stream composition,
cleanup, and process-wide thread exclusion remain open.

## Check both native next-header paths

A nonfinal dynamic block supplies the committed bit reader to the
next wide or short refill. The short route calls the same verified
FillLast helper used in the dynamic decoder, using the outer
caller’s linked frame and return address. The native result copy
and shared header guard either reach the next parsed block header
or branch to the truncated-header handler. The truncated case
proves the existing stream parser fails with the same remaining
input. Both successful routes retain the output prefix and end.

The proof takes the stated input and stack backing at the native
loop edge. Returning from the truncated-header handler through
cleanup, composing arbitrary sequences of blocks, and establishing
the whole-process theorem remain open.

## Share the two table release entries

The fixed and dynamic cache release sites share one checked
setup proof. Each site supplies its linked instruction and
stack offsets. The successful final dynamic block now runs
the cache selection and the actual non-null TLS cache route.
It carries the physical footer values and output window to
the next release instruction.

The proof starts with the recorded live table, TLS and stack
facts at the final native decision. It covers the cache setup
through (0x41b348) for the dynamic table. The local bin release,
other allocator outcomes, checksum and process exit still need
composition for this path.

## Check shared release through the local bin page flag

The fixed and dynamic cache releases now share the same checked
slab and bin arithmetic, acquire load, owner comparison and page
flag path. The final dynamic block reaches the first local release
store at the shared proof boundary. Its output window and the
native footer stay intact through the selected path.

The reached release theorem takes the documented live bin and TLS
facts, including ownership and the zero page flag. The heap stores,
retirement and alternate release paths, checksum and process
termination still require composition.

## Check shared heap stores and retirement dispatch

The fixed and dynamic decoder table release sites share checked proofs for
linking the freed node, updating the list head, decrementing the used count,
and branching on the remaining count. The reached-release proof takes a live,
locally owned dynamic page with one used node and disjoint heap, stack and
output ranges. It follows the native stores to entry of the shared retirement
function at `0x41cc28` and preserves the native footer and output window.

The retirement epilogue now recognizes the dynamic call site's linked return
address. The reached-release theorem stops at function entry. Retirement
metadata, the return to fixed-cache cleanup, and alternate cleanup paths
remain to be composed with the executable-level proof.

## Return from dynamic cache retirement through the linked call site

A successful final dynamic block now reaches the fixed-cache check at
`0x41b4ec` through the actual empty-page retirement function and the
dynamic call site's linked continuation. The two cache sites share the
retirement body, the register and stack restoration proof, the small
metadata proof over the allocator's stores, and footer preservation.
The native footer values, exact output window, and bit position relation
carry through the dynamic release.

The theorem takes the live cache, stack, and local quiet-page facts at the
final block, including a single remaining node and empty adjacent and remote
lists. The proof derives the post-store retirement metadata from those
premises. Establishing these premises on all reachable paths, proving
alternate release branches, and connecting the following cleanup to
checksum verification and process exit remain open.

## Connect quiet dynamic cleanup to checksum and Linux exit

The release-to-trailer interface carries the native footer, register and stack
relations, permissions, and preserved cells. The existing fixed-table path
and the final dynamic path use the same checked trailer and exit continuation.
For a completed dynamic block with a locally owned quiet allocation and an
empty fixed-cache holder, the proof follows the actual skip branch, carries
the exact footer from the compiled decoder, validates the output checksum, and
reaches the modeled process exit after stdout and buffer release.

The theorem starts at the completed native dynamic block. It takes the local
allocator, trailer, caller, and host I/O facts at that point, including a
matching checksum and a buffer release contract. Nonempty fixed-cache
cleanup after a dynamic block, malformed trailer and other rejection
paths, allocator reachability, and whole-program composition remain open.

## Join quiet releases for two live decoder caches

The same fixed-table proof runs from its selected release entry after either
a null dynamic cache or a completed dynamic release. When the dynamic and
fixed pages satisfy the supported quiet local-release conditions, the proof
carries the native footer and combined memory effects to the shared trailer
entry. It takes the fixed holder, owner and heap facts at the reached
fixed-cache check.

The common stream induction composes native steps with the recursive DEFLATE
specification by decreasing its existing fuel. It preserves success,
malformed-input and output-capacity results and uses only the architecture's
trace composition and state predicates. Instantiating its zero-fuel and
single-block premises for all reachable decoder states remains open.

## Follow coded trailer rejection to the native null return

The accepting and rejecting tails share reader packaging and the checksum
comparison. A rejected trailer selects the real decoder error branch;
that branch skips a zero-capacity output or calls the same native release
routine as the other allocator proofs. The return preserves the caller
frame, writes the null tag through the caller's result pointer, and takes
the linked return at `0x412a7c`.

The no-output case checks the path from the trailer entry to the null
return. The large-output continuation checks a locally absorbed release
from the native error-release call under its supplied allocator and
stack facts. The displaced-map and small-output cases, and the connection
from this return through the main diagnostic exit, remain open.

## Exit after a native decoder rejection

The native main rejection branch now takes the reached nonzero input
capacity as a parameter. It follows the encoded conditional select,
passes that capacity to the allocator, and retains the existing fixture
specialization. The null decoder return supplies the main frame, saved
registers, and input-buffer words through the caller preservation proof.

Under the large-input and cache-absorbed release premises, the joined trace
ends with exit status 2 and preserves modeled stdout. The trace proof
checks the pure decoder and cleanup steps and the linked exit syscall and
rules out clone attempts on this path. Reachability for the required caller
and heap facts, alternate release paths, and whole-process thread exclusion
remain open.

## Share the stream equation and establish its capacity bound

The fixed, stored and dynamic paths can use the same pure block header
equation. A positive native stored block now carries its committed byte
cursor and exact parser result into that equation. Its output prefix and
newly copied payload remain tied to the existing native copy proof.

A successful DEFLATE continuation cannot shrink the bytes already
decoded. The dynamic output-capacity branch therefore proves a bound on
the full successful stream result, including a nonfinal first block.
The shared induction now also accepts a remaining-bits bound that excludes
zero fuel. A total native single-block transition for every reached state,
including empty and failing stored blocks and arbitrary fixed blocks,
remains open.

## Include the fixed wide-literal route in the stream proof

The existing native fixed-literal return carries an exact coded-block result
with one codec step per symbol. A shared codec lemma carries that successful
result to the stream's bit-based fuel. The linked fixed-block decision now
preserves both the prior output prefix and the emitted bytes while taking the
final result or continuing at the exact next bit position.

This theorem covers the admitted sequence of wide fixed literals and its end
marker. The common symbol loop already accounts for matches and rejection on
the dynamic route. Reusing it with the wider fixed alphabets and carrying
all caller resources across block types remain open.

## Reuse the next header proof after a stored block

The native wide and short header readers now start from the same entry
condition after a coded block or a stored block. The stored backedge supplies
the zero reservoir, committed byte cursor, and output length. Both refill
routes use that state to read the next header, with the short route also
covering truncation.

The checked native LEN/NLEN comparison returns either the valid pair or
the stored error branch with an exact whole-stream rejection equation.
The stored input, stack and disjointness facts at those entry points
remain premises.

Native paired table preservation now takes the physical 288-slot bounds.
The dynamic construction still takes the dynamic header's limits. The
wider preservation theorem is available to the fixed symbol proof once
its native table state has been connected.

## Use the compiled fixed tables in the shared symbols model

The fixed constructor's actual native table bytes now supply the same
symbols table invariant as dynamically built tables. The proof translates
the native length, count, sorted-symbol and codeword fields, and checks
the packed root entries against the codec's direct lookup relation.
Every fixed root is direct. Subtable entries are read from native memory,
and the direct lookup proof rules out reaching them.

The common native literal-root load accepts either table shape under the
physical layout bound. The fixed specialization now uses its actual
288-entry literal and 32-entry distance alphabets. The constructor and
root load take the existing allocation, read-only data and stack facts.
Lifting the rest of the slow and fast symbol loop to the fixed alphabet
and proving its entry facts on every reachable path remain open.

## Run both native Huffman alphabets through the shared symbol loop

The fixed and dynamic callers use the same checked slow and fast symbol
loop. The common proof uses the physical 288-slot capacity of each
compiled code table. Dynamic header parsing retains its format bounds.
The linked dispatch still rejects reserved literal, length and distance
codes before reading the extra-bit arrays.

The fixed entry theorem starts at the native table constructor at
`0x419798`. It carries the original codec buffer and window through
cache installation and the actual fixed call at `0x41e3e0`. It uses
the same symbol-loop termination and outcome proof as the dynamic caller.
The result covers end of block, malformed input and output exhaustion
at the native caller return. This segment executes without a host call.

The theorem takes the existing table allocation, read-only data, stack,
buffer, and loop backing premises at constructor entry. It proves that
the fixed call retains the input and output window's bytes when both
ranges lie below the constructor stack region and are separate from the
table pair. Cache hits, processing the caller's returned result, arbitrary
block sequences and whole-process thread exclusion remain open.

## Match the first fixed block against the shared stream contract

The fixed decoder now consumes the complete native symbol-loop result
with the same linked dispatch proof as the dynamic decoder. For a
successful block it commits the returned bit reader and output end and
chooses the next-block or trailer path from the original header bit.
For malformed input or exhausted output it follows the linked error
dispatch. A check on the native return derives the caller frame from
stack restoration and the permissions preserved by the pure segment.

The stream proof uses the existing fixed Huffman alphabets and the common
Deflate block equation. It relates successful output and reader position,
malformed-block rejection, and the minimum output capacity to the existing
stream specification for the input. It takes the checked three-bit header,
read-only data, live allocation, stack and disjoint input and output
regions as entry facts. Fixed-cache reuse, deriving the entry facts from
all preceding blocks and allocator paths, and the whole-process theorem
remain open.

## Match a cached native fixed block against the Deflate stream contract

The cache-hit proof starts at the ELF's fixed-table test at `0x41972c`.
It checks the nonnull branch to `0x419a84`, bypassing the constructor,
then follows the linked call at `0x41e3e0`. The cache test and call
setup keep the shared input, output window, and live tables outside
their local stack stores.

The fixed cache miss and hit share the symbol loop and the native result
dispatch. Both use the original header bit and the same pure stream
equation for block end, malformed input and output exhaustion. The cache
hit takes the live native table witness, backed stack and buffers, and
decoded header as entry facts. The enclosing block loop still has to
establish those facts across earlier blocks and allocator transitions.

## Match the native stored-payload guards against the stream contract

The native checks at `0x419530` now cover an admitted payload, a short
payload, and an output window that would overflow. All three cases use
one proof of the linked input and output comparisons. Short data follows
the invalid-input branch at `0x4196f0` and records the malformed-input
tag at the decoder error join `0x41b778`. Output exhaustion records the
capacity reason at the same join.

The existing Deflate specification supplies the corresponding stream
equation. A short payload rejects the stream. An admitted stored block
supplies the input slice and next position, ready for the checked copy or
empty-copy path. When output capacity is insufficient, the proved size
of the stored payload bounds every successful result of the whole stream.

The theorem starts after the linked length fields have been read with
their valid complement. It takes the actual input bytes, the byte-aligned
header, and a backed caller frame as premises. Truncated length fields,
joining the copy and tail paths for every block, and the whole-process
theorem remain open.

## Check truncated lengths and empty stored blocks at the native dispatch

The stored reader now shares the native LEN/NLEN availability comparison
between the path that reads four bytes and the path that rejects early.
The latter writes the malformed-input tag before joining the normal
decoder error path at `0x41b778`. The stream theorem checks that an
aligned short length field is rejected by the existing parser.

A dispatched empty stored block follows the native copy bypass. It
advances the input by the four length bytes, preserves the output window,
and chooses the next header or trailer using the saved final bit. The
stream proof uses the same stored block equation as the positive copy.

These checks take the saved header, buffer geometry and stack backing
at the stored dispatch as premises. The individual stored outcomes must
still be packaged into the enclosing block loop with caller and allocator
state carried across successive blocks.

## Derive the stored length wire fields from the native input buffer

The stored reader's two native halfwords now agree with the codec's
four-byte length prefix directly from the input buffer relation. The
proof calculates both linked addresses, derives their read backing
below the caller frame, and relates the bytes and endianness to the
same original list consumed by the Deflate parser. It also relates the
payload address to the exact source slice.

The checked native LEN/NLEN comparison takes these derived witnesses.
For a mismatched complement, the proof follows the actual malformed
branch, writes the decoder error result, and proves rejection by the
shared stream specification. It requires the full four-byte header and
the recorded buffer and stack backing. The general decoder still has to
carry those backing premises through every reached block and host call.

## Check every stored outcome from the linked stored dispatch

One theorem starts at the native stored dispatch at `0x4193e4`. It
derives the aligned input cursor, reads the length bytes when present,
and chooses the checked native path for a nonempty copy, an empty
block, missing length or payload bytes, an invalid complement, or an
insufficient output window.

For a valid copy the native memory footprint and byte values come from
the original input and output regions. The theorem proves that the
committed output prefix is exactly the previous prefix with the payload
appended, and checks the next bit position and final-block decision.
Malformed results agree with the codec, and capacity errors bound every
successful completion of the input stream.

The theorem is lifted into the single-thread Linux process model.
This segment has no host calls or clone attempts. It takes the
decoded stored header, live stack and disjoint input and output
regions at dispatch as premises. Carrying those premises and the
live caches between arbitrary blocks remains part of the end-to-end
proof.

## Carry stored blocks and live caches into the next native header

A successful stored dispatch now supplies one memory-effect contract
for both empty and positive payloads. It preserves the caller's
permissions, stack pointer, saved registers and untouched slots,
and describes changes outside the output slice. The positive copy and
the zero-length bypass feed the same result interface.

From those effects, the nonfinal stored result supplies the shared
next-header reader entry with a cleared reservoir, the exact advanced
cursor, and the live input and output regions. Shared footprint proofs
also preserve any disjoint native Huffman table pair and saved caller
cache words across the stored step. Those proofs use the original
region separation and stack backing as premises.

This composes the stored result with the next native reader. Carrying
the corresponding footprint through the coded-symbol loop and through
the allocator and host transitions remains necessary for the entire
decoder theorem.

## Preserve memory across the successful coded-symbol loop

The common symbol proof now keeps an explicit memory effect on a
successful return. The fast and slow endings preserve the bytes below
their linked scratch region outside the output window. The loop
carries that fact through consecutive literals, matches and refills,
and carries it through the prologue for both native symbol callers.

The native fixed and dynamic call theorems supply this effect from
their linked entry. A shared proof uses it to keep all live bytes and
permissions of a disjoint Huffman table pair below the complete
symbol scratch region. The proof uses a 2336-byte reserve at the
symbol loop and a 3984-byte reserve from the original callee entry.

Preserving the decoder's saved cache words, lifting the effect through
the enclosing block dispatch, and the launch-to-exit composition
remain open. The checked effect in this checkpoint concerns successful
coded returns.

#### Preserve decoder caches through a successful coded block

The linked fixed and dynamic callers now preserve their upper stack bytes through successful symbols execution and the shared block decision. The proof follows the slow decoder, fast budget reentry, and both successful symbol returns. It covers the saved cache words at offsets 3120 and 3128 from the decoder stack pointer. The checked write ranges bound the claim to offsets 3056 and above. The symbols callee uses the corresponding offset 4704 after allocating its 1648-byte frame.

For a reached nonfinal fixed or dynamic block, the same success proof supplies the next native reader and output cursor at 0x418c48. The reentry theorem carries the buffered bit position, backed decoder stack, input bytes, output permissions, and the composed memory preservation fact. It takes live input and output regions, their separation, and the input's clearance from native scratch as premises. The same memory relation preserves disjoint Huffman table bytes across the result commit.

Cache construction and the allocator still need to establish the backing used to enter and repeat this step. The ELF bytes and Grace fixture results are unchanged.

#### Rejoin the next header from a live fixed-table cache hit

The linked native fixed-cache check now carries the memory invariant from 0x41972c through the actual symbol call and the result commit. On a successful nonfinal block, the existing Deflate stream equation and the next header at 0x418c48 refer to the same native result. The reader, decoder stack, input bytes, output backing, and saved cache slots are available at reentry under the live-cache and stated memory premises.

The shared reply dispatch now carries a success witness through the returned result without changing the decoded, malformed, or capacity cases. The proofs about the caller use the linked preservation of the input base and limit registers. This checkpoint supplies the warm fixed branch. The first fixed construction, full dynamic header and table prefix, and allocator still need to establish the corresponding next-iteration invariant.

#### Establish a live fixed cache on its first construction

The linked route from 0x419798 now uses the same native result-commit and next-header proofs as the warm fixed path. After a successful nonfinal block, the native reader and the existing Deflate stream result agree at 0x418c48. The checked state carries the new fixed cache pointer and native Huffman table, preserves the dynamic cache word, and retains the live decoder frame, input bytes, and output backing. The proof starts with the reached table reservation and uses the recorded disjointness and stack-clearance premises.

The shared coded-block trace now lifts into the single-thread process with no clone attempts for either linked reply site. This applies to the framed decoded, malformed, and capacity outcomes of the pure segment. The earlier allocator and later host paths still need to be composed before this establishes thread exclusion for the process.

#### Carry the reached dynamic table into the next header

After the linked literal and distance Code calls have measured the alphabets, the dynamic path uses the existing guarded fills and symbol loop. The successful reply carries the constructed native table through the result commit. The nonfinal branch supplies the reader at 0x418c48, the exact buffered bit position, backed input and output regions, and a live decoder frame. The newly used dynamic cache word and the original fixed cache word both retain their expected values.

The proof takes the measured input bytes and unchanged permissions from the existing native table construction and caller backing. It requires the live caller's input allocation, register values, stack, and the two stated clearances from native scratch. Connecting those premises to the full HCLEN prefix and allocator remains open. The saved ELF and the independent native Grace fixtures are unchanged.

#### Rejoin the next header from the first dynamic refill

The linked dynamic trace starting at 0x41a0b8 now carries the original decoder stack, input base, size, and memory permissions through header refill, counts, widths, and the HCLEN loop. The proof carries the size across the actual Code calls and uses the reached construction theorem for reentry. A successful nonfinal result supplies the next native reader at 0x418c48, input and output backing, the decoder frame, and the reader's cursor, count, and output-size bounds. The checked Deflate stream equation refers to that same linked result. Earlier malformed and capacity cases use their existing codec evidence.

The result takes live input permissions, a backed caller frame, and the recorded wire and table clearance from the initial stack. The fixed and dynamic cache words at the measured Code-call state are preserved through the remaining dynamic path. The proof from the cache gate or allocator to the first refill, and composition over an arbitrary sequence of blocks, remain open.

#### Reuse dynamic reentry after a cache hit or the allocator return

The linked warm dynamic cache route at 0x4193c0 and the linked dynamic constructor return both supply the same proof at the first refill. The warm route transports the live frame and input permissions through the cache branch. The constructor-return route recovers the original input registers and the frame permissions at every backed decoder slot from the checked allocator return. Both routes carry the existing stream equation and next-header result under the recorded memory and guard premises.

The constructor-return theorem starts with the reached encoded heap-table result and the low input allocation. It leaves the preceding allocator route and the whole stream induction open. This checkpoint uses the same fixed ELF and Grace fixtures.

#### Carry the caller backing through the next outer header

One theorem follows either linked header refill from 0x418c48. A decoded header reaches 0x4193c0 with the existing header contract, live input and output backing, the source pointer, and the backed frame and short-refill scratch. Both native refill paths expose their memory effects. The same proof reads unchanged caller words below the first native header spill and above the last one, including the fixed and dynamic cache words. A truncated short refill reaches 0x418e94 and agrees with the codec's malformed-stream result.

Both outcomes lift to the Linux process with no clone attempts on this segment. The proof takes the reached reader, source slot, writable frame, scratch, and input and output bounds as premises. The fixed ELF is unchanged.

#### Execute the following header read after a successful coded block

The symbols and decoder-commit proofs now preserve the stack guard and the decoder locals below offset 176. Those checked effects retain the source pointer at offset 136 and the writable short-refill frame. With the native next reader and live regions, the checked continuation executes the next wide or short header read.

The warm fixed route from 0x41972c now composes the symbol call, nonfinal commit, and following header refill into one native trace. The previous block's Deflate stream equation and the following header refer to the same intermediate reader and output. The proof includes the next header's native truncation rejection and takes the live cache, buffer geometry, and stack backing as premises. Cold branches and the whole stream induction still need composition.

#### Carry a decoded outer header into the linked block branch

The previously checked wide and short header refills now compose with the actual block-type dispatch. The parser witness determines which of the stored, fixed, dynamic, and reserved branch addresses is reached. The checked dispatch preserves live input and output, stack and scratch, source pointer, output cursor, and the established header. The process trace for reading and dispatching a header has no clone attempts. The reserved branch reaches the native malformed-input join at 0x41b778, in agreement with the existing stream parser.

A separate linked proof takes a reached stored branch at 0x4193e4 through its existing native outcomes. On a successful nonfinal block it supplies the caller slots and stack guard to the same next header reader, then follows the reader to dispatch or truncation. It starts with the backed native branch, its output fields, and the input and output separation and clearance premises.

#### Run the following header reader after a dynamic block

The dynamic block proof now carries the original source slot through the two native Code builds and the actual call to the decoder's shared symbols loop. The committed block preserves the live input, output, stack permissions, and guard. A successful nonfinal block supplies the exact saved reader state to the following native header read, including both refill routes and truncated input. The header result and the stream equation describe the same trace.

This continuation can start at the first dynamic refill or consume the checked result from the warm cache and post-allocation constructor paths. The measured dynamic tables, backed decoder stack, disjoint input and output, and recorded input clearances remain premises of the respective entry lemmas.

#### Run the following header reader after first fixed-table construction

The first fixed-table path now carries the original input pointer, caller stack, guard, and permissions through the compiled table constructor, shared symbols loop, and nonfinal commit. Its successful outcome supplies the next native header read and the existing stream equation from the same trace. Both refill routes use the same coded commit lemma as warm fixed and dynamic blocks.

The first fixed proof starts with a reached constructor entry and the stated writable table, guarded stack, input and output memory. The whole executable still needs to derive those premises through its allocator and entry path.

#### Preserve both live Huffman tables through a dynamic block

The proof carries the fixed cache word through the native dynamic header, HCLEN loop, and both Code calls. The framed memory effects also preserve the disjoint fixed table through construction of the dynamic tables, symbol decoding, and result commit. A successful nonfinal dynamic block now leaves both live tables at the next parsed header, with their actual decoder cache words, table bytes and write permissions.

This continuation starts at the first dynamic refill and assumes an existing live fixed cache, disjoint table and output ranges, and the stated stack and memory backing. The header-refill cache lemma applies to either slot. Allocation paths and arbitrary stream iteration remain open.

#### Run a cached fixed block after a nonfinal dynamic block

The native dynamic continuation carries the original caller slots, guarded stack reserve, linked constants, buffer bounds, and both table caches through the following header read. If the next parsed block is fixed, the actual native dispatch enters the warm fixed cache branch. The fixed symbols proof then runs using that same reached caller state and cache. The input reader and output window agree across the handoff, and the fixed stream contract holds for those bytes and the measured bit position.

This proves a native dynamic-to-fixed trace starting at the framed dynamic refill under the stated live cache, allocation, and memory premises. Truncation has its separately checked codec rejection. The full stream induction, reached allocator states, and Linux exit composition remain open.

#### Reach the warm dynamic branch from the parsed header

A parsed native header with a live dynamic cache now supplies the exact wire bytes, writable Code object, stack reserve, original decoder words, and linked constants for the warm dynamic entry. The native dispatch and cache selection lead to the existing dynamic header, table construction and symbols proof. On successful nonfinal output, both cache slots and both native tables are available at the next parsed header.

The branch starts at the reached native parser result and assumes live, disjoint buffers and caches. The cold allocation path and arbitrary whole-stream iteration remain open.

#### Close the stored continuation from the parsed header

The reached native header now supplies the stored block's caller and dispatch. The proof covers the native length reads, byte copy, malformed inputs, and insufficient output capacity. For a successful nonfinal block, the following native header carries the same decoder locals, guarded stack reserve, linked constants, and buffer bounds. Either cache may be empty or live. The copy and refill preserve the empty slot or the live slot, native table bytes, and write permissions.

This gives the stored case of the loop from a framed parsed header through its next parsed header. This also covers streams that start with stored blocks and empty caches.

#### Preserve the decoder state through a warm fixed block

A reached fixed header and live fixed cache now carry the same decoder state through the existing native symbol loop, result commit, and following header read. The dynamic cache may be empty or live. The proofs retain the caller's geometry, stack reserve, slots, constant data, both cache words, and any live table bytes under the stated disjointness premises.

This gives a repeatable cached fixed transition from parsed header to parsed header. The original native trace and its stream equation are returned together with the continuation state. First allocation, the full stream induction, and process completion remain open.

#### Continue warm dynamic blocks with either fixed-cache state

The dynamic continuation now uses one proof for the inactive fixed cache. The checked path preserves an empty fixed slot or the live fixed table, together with the newly built dynamic table, caller words, guarded stack, linked constants, and buffer bounds. This covers consecutive dynamic blocks in streams that have yet to build a fixed table.

The previously checked dynamic-to-fixed proof uses the live-cache instance of the same continuation. Both variants assume the recorded warm table, guarded memory and separated buffers. Cold construction and the whole-stream and process theorems remain open.

#### Reduce the remaining Deflate fuel at every native block advance

Successful stored, fixed, and dynamic blocks advance the actual reader within the input. The stored proof uses the decoded LEN/NLEN position and native byte alignment. The fixed proof uses the symbol reader's progress. The dynamic proof combines its reached header result and the shared codec's bound on the remaining bits with the native symbol progress. The same bit-count bound preserves sufficient fuel at the following header.

The process trace interface now composes linked decoder paths while retaining the proof that none of their observed events is a clone attempt. Pure native segments use the existing Linux process lift. Whole-process exclusion still needs replay of the remaining runtime paths.

#### Bind the native block branches to the shared stream induction

The stored and cached fixed branches now supply transitions for the existing Deflate stream induction. A successful nonfinal branch feeds the reached parsed header and exact output into the next iteration, with sufficient fuel from the checked native bit advance. A final success supplies the linked trailer state, output bytes, and remaining bits. Malformed input, a truncated following header, reserved blocks, and insufficient capacity produce their native rejection states and the corresponding codec result. Each of these traces carries the proof that its events contain no clone attempts.

The stream theorem is instantiated with native parser and terminal states. Its remaining branch premises are the dynamic and cold coded paths. The process proof still needs allocator and exit composition from launch through runtime.

#### Bind dynamic blocks to the same stream induction

The dynamic codec outcome now carries a checked correspondence with its actual native result. Its end word and bit position agree with the native block commit, and a native table or header rejection is distinct from an exhausted output window. This supplies the dynamic transition of the shared stream induction from the reached warm dynamic entry. A nonfinal success carries the live dynamic table and the empty or live fixed cache into the next iteration. Final success supplies the native trailer state. The exact trace retains the no-clone-attempt result on this pure segment.

All four header types now have stream-transition proofs. The coded cache-miss branches still need their reached allocator states, and the process theorem needs to join the decoder result to Linux cleanup and exit.

#### Run the decoder induction across arbitrary block sequences

The native decoder step now uses both cache words and the heap layout as part of the state carried between blocks. The stored, cached fixed, cached dynamic, and reserved branches discharge their own step obligations. The shared Deflate stream theorem then iterates those steps with a fuel bound derived from bit progress, preserving the reached Linux trace and its no-clone-attempt condition.

The theorem starts at a parsed native header. It takes two explicit step proofs as premises for a fixed or dynamic cache miss. Those premises must account for the reached allocator and produce the same continuation or terminal state. Linking this decoder result to launch, checksum and Linux cleanup remains open.

#### Reach the shared allocator from either cold Huffman cache

An empty fixed or dynamic Huffman cache at a parsed native header now takes its actual native dispatch and executes the corresponding MIR-checked table constructors. Both callers use the same native code to stage the pair, classify the request, and enter the warm allocator at 0x4221a0. The proof derives both nested frames from the guarded reserve and carries the input operands, saved return slots and permissions. The existing warm arena and TLS facts transfer across the dispatch. The resulting Linux trace carries an explicit proof that it makes no clone attempts.

This checkpoint ends at the allocator entry. It requires the measured warm arena shape and a 170,816-byte guarded reserve. Allocation, installation and return into the block induction still require reached heap metadata and the remainder of the native allocator trace.

#### Share the reached allocator handoff and table return

The warm allocator handoff now takes either decoder caller. It derives the queue-unlink stack and the saved constructor operands from the same reached allocator call and guarded reserve. Both cache misses run to the exact queue-unlink entry with their own decoder caller and a checked no-clone-attempt trace. The mixed fixture uses the same handoff.

The queue-unlink and native copy lemmas now compose through either linked return address when given the mapped segment and queued-page metadata at unlink. The returned state has the table pointer, restored decoder stack and input registers, and the allocator's ownership of the table. The proof still needs to establish that metadata from launch and to carry the MIR table encodings and cache installation into the decoder loop.

#### Return both MIR-encoded table pairs to the parsed decoder

The warm allocator path now carries the two encoded MIR Table::new results from the native constructor stack through queue unlink and the native copy into the allocated heap pair. The same byte-transport lemma serves the existing first-allocation path. Queue-page metadata assumed at the parsed header is carried to the actual unlink call. The proof checks both native constructor returns on one trace from the parsed header through dispatch, allocation and copy. It retains the parser's stack and caller words, both input operands, unaffected heap cells, the new table's allocation owner and a proof of no clone attempts along that trace.

This checkpoint applies when the parsed header has the stated warm arena, queued page, and guarded reserve. The decoder still needs the table installation and continuation at these return boundaries. The process proof must supply the allocator invariant from launch, including each reachable allocator route, and close the trailer, cleanup and exit paths.

#### Resume the fixed and dynamic decoder with the installed cache

The dynamic continuation takes the reached native constructor return, installs the returned heap table in the dynamic cache, and runs to the shared HCLEN reader entry. It keeps the parsed header, the inactive fixed cache and the exact MIR table encodings through that prefix. The fixed continuation uses the existing linked Code::set and fill proofs, installs the returned table in the fixed cache, and reaches the common symbols entry with the native table for the fixed code lengths. Both prefixes extend the decoder's explicit proof of no clone attempts.

The allocation proof also derives that input bytes and the output window survive the cache miss when the buffers lie outside the allocator's write regions and below the reserved frames. Completing the cold stream steps still needs to apply these facts through the decoder's following-header, trailer or rejection continuations. The runtime must establish and maintain the placement and queue premises from launch.

#### Run cold dynamic decoding through the shared stream proof

The warm and newly installed dynamic tables now use one refill preparation proof. It derives the native reader, output arguments, guarded frame, and fixed data for the HCLEN prefix. After the checked allocation, the cold path reconstructs those resources from the reached constructor return and the preserved wire and output buffers. The shared dynamic stream theorem supplies the codec equation and native continuation for the first dynamic block. The entry trace includes the allocation and HCLEN staging and retains its no-clone-attempt proof.

The allocation shape, queue, and buffer separation remain explicit. The whole decoder proof still needs to carry the inactive fixed cache and the new dynamic cache through the cold transition into the loop invariant, and to connect the first fixed symbols result to that same invariant.

#### Check the first fixed block and carry a runtime invariant through stream recursion

The native fixed-table return now supplies the original fixed block theorem, including the symbols loop, commit, and refill of the next header on a nonfinal success. The caller slots, fixed tables, allocator bounds and protected input and output buffers come from the reached constructor result. The checked block exposes the codec equation and shares the existing fixed decoder proof used by the earlier first-allocation route.

The common stream induction now accepts an invariant indexed by the reached machine state. The caller supplies the invariant at the first header and proves it at any header returned by the chosen transition. The same induction and terminal result apply without reference to a hardware instruction set. For the Grace proof, the allocator invariant still needs a concrete implementation that covers every reached runtime route. Both first-block continuations must also restore the full cache and heap invariant needed by the native transition.

#### Use one native fixed-block transition for both constructor paths

The first fixed block and the cached fixed block now use the same native stream-transition proof. The proof accepts the reached Linux trace and decodes a final success, malformed stream, or output-capacity failure using the existing codec equation. A nonfinal success keeps the trace through the following header and asks for the full decoder invariant only when that header parses. The premise refers to the state reached by the chosen native first-block proof.

The cached path supplies that invariant in the replay. The first-block adapter exposes the remaining obligation for a successful next header under the stated allocator and buffer premises. The process proof must still derive the native allocator invariant from launch and through cleanup.

The named replay uses AnTT’s content-hash display for proof terms. Both kernels still check the full imported closure, and each named result includes its axiom audit.

#### Restore the first fixed block's decoder invariant when the dynamic cache is empty

The first fixed symbols call now retains the caller local words, and the nonfinal commit carries its actual memory effects into the following header proof. From a parsed header with an empty dynamic slot, a fixed miss with the stated allocator and buffer premises supplies the complete native stream transition. On a nonfinal success the next parsed header has the fixed cache table, the empty dynamic slot, the caller words, the guarded stack, linked constants, and the output and input bounds. Final success and native failures use the same transition proof as cached fixed blocks.

A fixed miss after a live dynamic cache still needs the active allocator route and preservation of that dynamic table. The warm arena and queued segment are explicit premises of the certified first-allocation path.

#### Prove either first cache miss from the parsed header

The first dynamic miss now supplies the complete native stream transition when the fixed cache is empty. It keeps the inactive slot and guarded frame through the actual table installation, HCLEN path, and linked symbols return. The native transition carries the exact installed table through the next parsed header on a nonfinal success. The warm dynamic path uses the same transition proof.

Both first-miss theorems start at the parsed native header. Each derives the matching allocator, MIR-encoded table return, decoder outcome, and subsequent ready state under the checked warm arena, queued segment, and layout premises. Each segment carries proofs of no clone attempts. A second cache miss with a live inactive table and the runtime derivation of first and later allocator states remain open.

#### Select the next vacant page for a later Huffman cache miss

The same native medium-page scan now checks both relevant selections. With the output page occupied, it selects the second page as before. With the output page and one Huffman table page occupied, it skips both and selects the third page. Both cases share the linked entry, guarded stack, saved caller registers and the instruction proofs for skipping an occupied page and selecting a vacant one. The scan preserves memory and identifies the exact selected descriptor.

This checkpoint stops at the selected page. The later allocation still needs the native page activation, payload initialization and owned table return, with the preceding live table intact.

#### Share the mapping proof and activate the next vacant page

The x86 Linux `mmap` proof and the AArch64 Linux mapping bridge use the same checked reservation, refusal and page-grant lemmas from `RattleThreads.Mapping`. They share the accounting update and the rounded range of mapped, zero-filled bytes. The Linux model adapters supply each host's register and placement facts. The page geometry comes from the shared model's mapping budget, with 4 KiB in this x86 model and 64 KiB for the fixed Grace ELF. The replay audits the existing x86 `provides_mmap` theorem and both linked Grace mapping outcomes against the same lemmas.

On the fixed ELF, the medium-page activation proof now covers both the second and third pages. It sets the selected page flags, increments the segment's live-page count and proves that bytes outside the stack and those metadata writes retain their values. The third-page result starts from the checked scan with two occupied pages. It still needs to be composed with payload initialization and an owned table return from the reached allocator state. The decoder builds on the existing Rattle heap contracts for allocation and release.

#### Initialize the third page with the same native proof as the second

The checked warm page setup now uses the same descriptor lookup, payload offset, capacity computation, and metadata reset for the second and third medium pages. The composed third-page theorem starts at the linked allocator entry with two occupied pages, takes the third descriptor, and reaches the next queue stage with initialized block metadata. It preserves memory outside the allocator stack frame, the segment count and the chosen descriptor. This includes the two earlier descriptors and their payloads when their byte ranges are disjoint from those writes.

The theorem takes the arena placement, backing and page marks at the allocator entry as premises. Returning a new owned table also requires the queue and bin operations and the allocator caller's return.

#### Return the attached page through one native queue and bin proof

The warm attach proof now checks both the second and third descriptors through queue entry, linking into the empty queue and bin, and the native return to its caller. It preserves the earlier descriptors and leaves the newly attached page with initialized block metadata. The proof retains premises for the empty lists, valid segment and arena metadata, and backing at the native entry. The allocator still has to refill the free list and return an owned block to the table constructor before this path can discharge the later cache-miss premise.

The replay also audits the existing x86 `is_executable` theorem after the shared mapping change. The Grace bridge and the x86 executable theorem both check against the shared process model.

#### Return a MIR-encoded table through the third-page path

The fixed and dynamic cache-miss proofs now use the same implementation for the second or third page. From the parsed header and the recorded allocator entry premises, the linked path unlinks the queued segment, attaches the chosen page, refills and returns an owned block, copies both MIR-encoded tables, and restores the decoder caller. On the third-page path, the occupied descriptors stay intact. The result proves that heap bytes outside the arena, descriptor area, and new table are unchanged. It also carries a no-clone-attempt decoder trace over the covered constructor path.

The earlier live table can share the segment when its bytes are disjoint from the writes recorded by the allocation theorem. The remaining obligations include deriving the queued-page and buffer premises from reached states, installing the new table in the full decoder transition while preserving the other live table, and proving the whole-process result.

#### Continue the block stream with either inactive cache live

The fixed and dynamic miss proofs now extend the shared native allocator and MIR table return through cache installation, block decoding, and the following header. They keep the other cache's pointer and native table contents when the recorded placement facts put its bytes outside the allocator and decoder writes. This applies to the second and third medium pages. On a successful nonfinal transition the following header carries both cache invariants, the linked constants, the guarded frame, and the updated stream bounds.

This is a per-block theorem from a parsed native header and a matching allocation state. The whole-process proof still needs to establish and maintain the allocator entry state from the reached execution, compose the decoder with growth and terminal I/O and cleanup, and exclude thread attempts across the full trace.

#### Derive the initial warm queue from the reached startup state

The cold output allocation now supplies the warm allocator's TLS slot, arena inputs, and queued second page from recorded native effects. The proof derives page alignment, writable segment and table backing, the allocator counters and flags, and heap separation from the guarded stack. It then carries those facts through decoder initialization and the first fixed-header read on the existing mixed launch path. This prefix covers the recorded mixed input. The per-block theorems keep their explicit allocation and buffer premises for the general stream proof.

The next obligation is to carry allocator state through cache installation, later allocations and output growth so the remaining parsed-header premises can be derived on each reached path.

#### Derive buffer placement and expose the occupied-bin return

The check on the recorded mixed first-header path now derives the complete warm allocation premises for its decoder configuration, including separation of the new table from the input and output buffers. The proof uses the reached cold output allocation, the guarded reserve, and the fixed configuration values.

The checked native table return also records that the allocator bin head points to the attached page after the constructor copies its tables and returns. The resulting bin is occupied. The empty-bin premise of the checked later-miss transition therefore cannot be passed directly from that return. The next allocator proof must follow the occupied-bin path and derive the applicable page reuse, refill, or later empty-bin state from the reached machine execution.

### Occupied medium allocation through the free-list read

The allocator prologue and the empty delayed-list drain now take the actual bin head as a parameter. The previous empty-bin return and the new occupied-bin search reuse that proof and the same search frame setup. The occupied path follows the frozen ELF from the large-bin allocator entry at `0x4221a0` to `0x423920`. It preserves the page address, loads its successor, and uses the modeled AArch64 acquire load to read the remote-free word. The theorem takes a nonzero bin head, a readable page descriptor, a zero remote-free word, a quiet delayed list, and frame and address-separation facts at allocator entry. It covers both medium descriptor placements and leaves memory outside the allocator stack frame intact. Taking back local frees, extending a live page and returning the new block, and deriving the premises at the decoder's later allocation call remain open.

### Local free-list collection and extending a live page

The native occupied-bin proof now checks transferring the local free list to an empty allocation list and taking the nonempty-page branch to extension. For a 57,344-byte medium block with one live block and nine reserved slots, the extension calculates room for one more block, writes capacity two, and computes the new block and its next link. This proof reuses the first-refill word-store theorem with additional linked instruction sites. The constructor return proof now carries the empty local free list and capacity one through its table copy, so these facts can be supplied from the earlier allocation. The link stores, pop, and return still need composition with the decoder's later cache miss. All results remain conditional on the documented page placement, mapping, and input/output buffer premises.

### Shared release transitions and the 64 KiB ARM64 dispatch path

The x86 Linux unmap proof and the AArch64 Linux adapter use the same shared AnTT transitions for releasing pages or retaining them with a charged unmap. The AArch64 successful-release proof derives the actual service, rounded extent's mappedness, and instruction room from the reached syscall, process soundness, and host geometry. The existing 4 KiB dispatcher uses this proof. Its 64 KiB composition fixture checks a reached release of 65,537 bytes starting at `0x10000`. Both rounded pages disappear from the shared mapping and native cells. The mapping and native cell at `0x30000` retain their values.

The fixture starts with a matched, running process under `FollowsSourceAt`. It does not establish that refinement for the frozen ELF or prove that every reached release owns the padding in its rounded extent. The accepted Linux model rejects invalid addresses and zero-sized requests at this layer. The fixed runtime skips zero-length calls and ignores other return values. The complete proof must still justify syscall selection and ownership for the entire released extent, and account for any retained mapping permitted by its host law.

### Whole-allocation evidence at the source and optimizer boundary

The shared memory model now names an exact live pages allocation by its pointer and original extent. The separation-logic allocation token gives that witness. A whole unmap retires the logical allocation. The page geometry proof relates its logical bytes and source-rounded span to the host-rounded reservation when the source page size divides the host page size. The Grace regression checks an accepted 4 KiB MIR partial unmap of an 8 KiB allocation. Its next source byte remains live, falls within the rounded 64 KiB span, and the request fails the whole-allocation condition.

The optimizer proof transports the whole-allocation witness for a reached, awake mapping request, under the same assumptions used to match the optimized program's platform requests to the original program. The eventual release still needs a proof that lean-zip establishes the witness on every reached release and remap, and that its runtime owns the rounded host reservation at those points. The partial-unmap rule remains available to other MIR programs.

### Reusable host reservations and reached mapping requests

The shared heap refinement can grant and revoke a host reservation wider than the source page span. It retains the original MIR byte count in memory and history. A host grant proves ownership of every byte in the rounded reservation. For a positive whole-allocation release, the logical block retires and the same shared revoke proof handles both successful release and retention of physical pages. The release theorem requires ownership of the full host reservation at the reached state.

The separation logic can now check that each reached, awake unmap or remap names the original allocation. The ordinary staged source proof selects that policy. The whole allocation rules derive their evidence from the existing token. The existing partial-unmap test passed a development check under the relaxed policy. Its test harness imports classical axioms, so the integrated both-kernel replay leaves out that harness and includes the source-level partial-release regression from the previous checkpoint. Pool adequacy exports the evidence before choosing a reply, so the law covers any reached request even if it later fails, blocks, or is killed. The linked source verdict and the plain MIR instance adapter both preserve the law.

These are shared theorems. The frozen leaf program still needs a source verdict that instantiates the law, verified identity or pruning between that verdict's quoted MIR and the frozen input, and the global proof that every live source mapping owns its full Grace reservation.

The integrated replay exports the exact dependency closure of its named results from the elaborator cache. It uses the repository's AnTT item dependency graph, including bodies of sealed proofs, and retains the original module names and proof bodies. Both unmodified kernels check the resulting objects with an empty axiom allowance. The selected-object manifest identifies the material passed to the kernels. Running the kernels over the entire cache would also include unrelated declarations that depend on excluded classical axioms.

The replay script builds the small exporter from the pinned sibling AnTT source. To reuse a built exporter, set `ANTT_CLOSURE_EXPORTER` to its path. Keep the stock `antt` and `antt-core` on `PATH`. Run the usual `replay.sh --audit-symbols` command with the original checkout and frozen ELF. `--prepare-cache` stops after populating `ANTT_CACHE_DIR` if the exported objects need a separate replay.

### Process heap transitions and MIR pruning

The shared mapping transition uses one implementation for the existing x86 case and the host-rounded case. The post-map state carries ownership of the full reservation whether the executing thread acquires the shared picture or temporarily retains its mapping write. The whole-unmap process transition uses that ownership and the source's whole-allocation evidence, preserves the precise MIR history, and derives mappedness of the requested host span. The transition accounts for removal and retention of mapped pages.

The existing pruning refinement now transports reached whole-release evidence through a closed item-table prune when the same statics remain visible. It also preserves behavior with the supplied mapping budget, including the rounded counts of grants and refusals. The replay checks the generic transport, leaving the closed-list and table identities for the frozen lean-zip input as separate obligations.

### Ownership of live host reservations

The loader starts with no live pages allocations. The shared invariant assigns each live pages allocation ownership of its physically rounded reservation, including padding. A grant establishes the invariant in either caller-visible outcome of the allocation. A whole release consumes the existing ownership and preserves every other allocation's reservation, whether the released pages physically disappear or remain mapped. Changes that preserve a block's shape preserve this ownership when the owner table is unchanged.

These local laws still need to be composed over the reachable steps of the frozen process. The replay supplies the reusable facts for startup, the shared map and unmap transitions, and memory updates with unchanged allocation geometry.

### Host-page remapping and reservation alignment

The shared remapping proof now takes separate source and host extents. It
uses the same placement, data preservation, and synchronization proof for
legacy 4 KiB partial releases and whole host reservation releases. Its 64 KiB
entry uses a live whole-mapping token and the owned reservation extent.
The reservation invariant carries proof that each live allocation base is
aligned to the host page width. The alignment comes from the actual grant. Whole unmap and remap share
the same retirement lemma. Remap then grants the new aligned reservation
and transports the ownership invariant through the store and both returned
charts.

The frozen ARM64 runtime's remap SVC has success and refusal lemmas indexed
by host page width. The success lemma requires a reached source call and
the model's placement and availability evidence. These proofs establish
the shared mapping transitions and native request shapes. The reached
allocator and unmap caller composition and the whole executable theorem
remain open.

### Retained mappings and the runtime unmap result

The native Linux model now allows an aligned, positive, nonwrapping
munmap to fail with ENOMEM and leave its memory intact. This admits the
documented failure when a mapping would need to split and the kernel
cannot create another mapping. The model allows this refusal for any
well-formed request, so the proof does not depend on kernel VMA merging
or limits. See the [Linux munmap manual](https://man7.org/linux/man-pages/man2/munmap.2.html).

The ARM64 simulation uses the shared retained-pages transition. It
preserves the native memory and shared mapped addresses, charges one
unmap, and emits no successful-unmap event. A 64 KiB fixture checks both
replies for a request covering two host pages. The linked stub proof
uses the configured host page width. A zero length returns without an
SVC. A nonzero aligned request issues munmap and returns MIR unit for
any modeled syscall result. The existing four-kilobyte runtime contract
uses that same proof.

The shared process proof can obtain a whole-mapping witness from the
actual awake MIR state immediately before a runtime request, given a
whole-mapping verdict for that source. The remaining work is to bind
the lean-zip source verdict to the frozen MIR and use these results in
the full process proof. Both release fixtures still start with a
process satisfying the existing source refinement.

### Share loader and fair-process proofs across host page sizes

The shared process refinement now takes the host mapping budget through
startup, stack claim, rehosting, step summaries, and MIR usage accounting.
The same fair-run proof derives both prefix explanations and a fair MIR
run. The existing x86 theorem uses the shared assembly of these proofs with
its four-kilobyte page profile.

The new theorem takes a loader witness for the selected profile and a
per-step simulation from the prepared process. It returns the existing
FollowsSourceAt relation, including soundness and the reached-request
obligations. The Grace instantiation still needs the 64 KiB preparation
witness and a per-step simulation for its linked program, including the
whole-release policy and reservation invariants. The proof here does
not assume that the complete frozen program has already been linked to
MIR.

### Runtime accounting and single-threaded page delivery

The shared accounting proof now checks book balances, failed requests, and
MIR step usage with the selected host mapping budget. The existing x86 path
uses the four-kilobyte instance. Its remap proof still receives the bound
needed by five-level paging. The ARM64 simulation uses the old extent and
the modeled destination availability.

A reached MIR state with a proof excluding spawn has at most one thread.
For any present native task related by the shared invariant, only that task
can hold a just-granted page. This establishes the delivery property for
the full host extent, including padding. The proof uses the reached source
state and does not assume the conclusion of the process refinement.

An empty unmap retires the zero-byte source allocation without removing
its physical reservation. The shared chart is unchanged and every other
live reservation keeps its owner and alignment. The linked stub skips
the SVC in this case. The frozen ELF still needs a composed operational
simulation that supplies the no-spawn and whole-allocation evidence at the
actual instructions and carries the reservation invariant across all paths.

### Cover every modeled reply to a reached ARM64 unmap

The proof now derives the end of the rounded native request from the
mapped address space at the reached syscall. That bound places the
request in the modeled Linux syscall relation for the selected page
profile. The existing 4 KiB ARM64 dispatch uses the same argument.

The reply proof covers the native success and ENOMEM branches from that
reached state. Success removes the full rounded span and preserves
unrelated bytes. ENOMEM leaves the mapping and native memory intact and
charges the attempt. EINVAL for a zero length or unaligned base
contradicts the admitted service. This local proof uses a maintained
source-refinement witness at syscall entry. Applying it to every frozen
lean-zip execution still requires the operational simulation.

### Constrain the reached runtime services

The ARM64 Linux classifier never emits page advice or deferred discard
services. A shared process-step induction carries this property from the
initial task through each reached process state, including kernel steps
that change another task. This proof depends on the host classifier and
loader task shape. It does not depend on the application refinement.

For a no-spawn source, the shared soundness proof now uses the same
instruction and runtime facts across page sizes. When the classifier
rules out deferred mapping services, the explicit page-specific inputs
are the unmap and remap obligations. The shared source reachability also
excludes entry to the thread-creation service before any result is
returned. This uses the source no-spawn proof and the reached shared
invariant. The final executable still needs the operational simulation
connecting those premises to every linked instruction.

### Use reached MIR mapping requests in the shared page proof

The shared map, unmap, and remap rules now take the existing synchronized
MIR state as input. The host unmap and remap rules derive whole-allocation
evidence from the exact pending request and the source verdict. The unmap
rule also derives host-page alignment from the live reservation. A
zero-size unmap uses its logical-only path.

Returning a result carries the reservation invariant in the same
shared witness as the usual memory and synchronization proof. The grant
and remap laws cover both the ordinary returned chart and the chart
with the new page write still held. Applying these rules to Grace still
requires connecting them to the operational dispatcher and preserving
their premise through nonmapping steps. The exact lean-zip source verdict
and linked program proof remain open.

### Preserve reservations during ordinary machine steps

The shared proof preserves the same reservation owners and host-page
alignment through trace and sleeper changes, idle instructions, normal
instructions, cache instructions, and both ordinary and early store
buffer landings. These lemmas refer to the shared witnesses returned by
the existing instruction proofs.

Changes to block contents that preserve the block shape and changes to
blocks of other kinds use reusable replacement lemmas. The remap proof
uses the shape lemma for its copy step. The remaining extensions need
to carry reservations through source stack/TLS and transfer rules, and
then use the strengthened shared witness in the actual process dispatcher.

### Preserve reservations during local MIR and buffer operations

A local step returns the existing operation witness and a proof that the
new chart owns the physical reservations corresponding to its live
logical mappings. Stack allocation and cleanup reuse the law for
replacing a non-mapping block. Loads, stores, exposure, and static
lookup preserve the shape of every mapping. Buffer send and fill use
the same argument inductively over the actual plain loads and stores.

The previous sharing-law entry points project the original witness.
The stronger entry points are available to the page-aware dispatcher.
The frozen ELF still needs the full simulation that uses those entry
points at reached steps.

### Carry the release page size through the shared call plan

The stub proof, Solo call plan, and process settlement use the same
page size when deciding whether a positive-size release is aligned.
The native ARM64 unmap proof provides the indexed stub contract directly.
The existing x86 theorem continues to use the 4096-byte instantiation
and its original partial-release proof. In whole-map mode a rejected
alignment test is discharged from the actual reached MIR request,
the source whole-mapping verdict, and ownership in the current chart.
A zero-size release still follows the no-syscall path.

This indexes the alignment decision. The shared syscall-response
dispatcher still needs page-aware effects and accounting, with
reservation preservation in the full running invariant.

### Match reached mapping replies to the shared MIR effects

The machine witnesses that grant, release, retain, or move the physical
pages feed the shared source transition and ownership proofs directly.
Each result carries a source-operation witness and a reservation
invariant for the actual post-step process. The grant and remap rules
recover allocation checks from the kernel transition. The release rule
handles both outcomes with the same logical release.

The release and remap rules require the reached source's whole-mapping
verdict. A remap grant also requires that the request grow the
allocation. The complete process simulation still needs to invoke
these reply rules at each reachable service.

### Match a direct release reply in the process simulation

The existing x86 partial-unmap handler and the whole-mapping handler
now use the same source-step and resumption proof. The whole-mapping
handler accepts the actual kernel transition. On successful release it
restricts every task's stable addresses over the host reservation.
On a retained mapping it still consumes the original logical release
and resumes using the observed result. The handler takes a conversion
from reservation ownership to the simulation's sharing witness.

This connects the reached whole-mapping unmap reply to one process
step. The shared simulation still needs a Grace instance of the
strengthened sharing laws and a dispatcher that selects the handler.

### Tie the native table constructor to its original MIR unit

The two complete MIR units select the same function that the table
checker quoted from the compiler dump. Kernel reduction checks all
function fields and the three relevant layouts using the linked type
declarations. At a valid call, the actual MIR entry performs its frame
and table reservations and yields the existing verified table value.

A fixed-length symbolic runner can verify a fragment whose final PC is
an arbitrary saved address. The native constructor's epilogue and
return proof use that runner. The two original call sites use the same
proof instantiated with their saved return addresses. The native proof
still takes frame and output-placement premises. The reusable function
certificate must discharge those through the calling convention and
replay after a code-layout change.

### Use the real caller result slot in the native table refinement

The native checker now needs permissions only in the callee frame and
the caller's result slot. The copy proof checks permissions on those
two explicit ranges. The
existing caller proofs supply the narrower facts from their current
frame witnesses. The shared AArch64 calling convention gives an x8
result slot of exactly 28,176 bytes for the linked Table::new type.

The native constructor result is now related to the encoding computed
from the original linked type declarations and the actual linked MIR
entry. The theorem still needs an adapter from the shared call and
instruction simulation to the native entry facts. The remaining obligations include
the pre-entry frame guard and ABI return register preservation for all
callers.

### Lift verified copy and repeat code into the shared instruction proof

A running trace with an unchanged singleton exclusive-store oracle
executes no exclusive stores. An instruction that consumes the choice
leaves the oracle empty, and subsequent instructions cannot replenish
it in a trace without syscalls. The shared refinement erases the
unchanged choice and replays each instruction under its real rights.

The existing native copy and repeat results now give shared
instruction continuations. They retain exact written bytes, preserved
registers, and bytes outside the allowed writes. They take an initial
memory agreement and the copy or repeat entry requirements. The
constructor epilogue also checks as a shared instruction fragment
with an arbitrary saved return address. Its first source reservation
is now checked even when the call's types or arguments are invalid,
provided instance dispatch selects the captured function.

The follow-up function certificate must establish the memory agreement
at each call and join these fragments with the frame guard and the
rest of the constructor. The checked whole-process release handler
still needs to be used by the Grace dispatcher.

### Verify the inline AArch64 stack overflow path

Function and thread refinement share one overflow-site interface. x86
and the test processor identify their linked overflow routine. The
AArch64 backend can also identify an aligned `brk #0` anywhere in
executable image bytes. The ARM service classifier recognizes this
outcome at both mapping widths.

The frozen Table::new prologue writes its saved frame pointer and link
register before testing the 58,000-byte frame. The low-stack proof
requires only that 16-byte save area to be writable. It follows the
actual fall-through at `0x4219cc` in the 64 KiB ELF and proves a
shared overflow outcome paired with the first reservation in the
captured MIR. The shared proof takes the caller's MIR entry, image
byte agreement at the trap, initial machine memory agreement, and
the low-stack inequality. The complete linked certificate still has
to establish these from the reached state and compose the successful
path.

### Compose the complete successful Table::new trace

The existing symbolic fragments now carry preservation of x19 through
x28 and of the exclusive-store oracle. The return proof restores x29
using its saved stack word. The full trace can also be replayed in the
shared function simulation, starting at the frozen constructor entry
and ending at the caller's return address. It takes the applicable
stack and result-slot permissions and initial agreement between the
native and shared machine states.

A shared lemma consumes the frame and table reservations from the
actual linked MIR entry and leaves the denoted table ready to return.
The continuation receives the real result encoding, machine and MIR
states, and ownership of the framing proof. It still needs to
construct the standard function exit from these facts and derive the
entry premises from the reached caller.

### Check the entered Table::new call against Rattle's common function exit

For a well-typed entered call of the linked constructor, the shared
refinement checks either the inline stack overflow or the normal return.
It derives the actual frame and result-buffer permissions from the
entered ABI and shared private stack ownership. The shared exit
checks the return address, restored stack pointer, x19 through x29,
exact result encoding, and preservation of MIR memory and the caller's
private bytes. The proof uses the general rules for stack privacy,
representation of bytes without provenance, and the function-exit
record.

This certificate takes the linked entry and trap bytes, the selected
MIR instance and original declarations, the loaded text agreement,
and a stack above the linked image. These are the remaining binding
obligations when composing the full ELF and its verified callers.
The fixed native constructor shares these exit rules with x86. Replay
of a register- or frame-perturbed ARM64 rebuild is still open.

### Bind the direct constructor call to the frozen ELF

A checked ELF64 symbol reader confirms that the named Table::new
symbol is a 656-byte function at `0x4219b4` contained in an executable
section. The compiler capture binds its name `rt_f28` to MIR function
`24ef6f9b11240ea6`. The proof uses the original ELF file bytes in the
shared image, agrees with the 64 KiB loader on the entire text range,
and checks the inline trap from those same bytes. The raw proof state
comes directly from the shared processor state.

A shared function-simulation lemma closes the certificate for the
entered direct call. Its remaining premises express reached state:
protected text, a stack above the image, the direct instance, and a
valid ABI and MIR entry. The rest of the image is supplied by the outer
link proof.

### Use one host mapping budget in reserve, grant and refusal proofs

The shared thread accounting invariant now carries the host mapping budget.
The legacy x86 path uses the 4 KiB instance. A 64 KiB instance charges the
host-page reservation once, when the request starts. The grant uses that
existing advance. A refusal advances the source using the same request and
refusal budget. The standalone grant geometry lemma makes its address-space
cap explicit.

The common dispatcher covers the three map progress transitions from a
reached thread service. It returns the renewed physical reservation chart on
grant as well as the logical sharing invariant. Generic kernel housekeeping
is handled separately by its dispatcher. The full 64 KiB process invariant
still needs whole-release and remap integration, entry-state construction,
and proofs for the real linked allocator paths.

### Carry the reservation chart through a whole-mapping release

The shared function that renews a thread after a service now exposes the
exact renewed local state. Whole-release uses that equality to retain
the host reservation chart when the kernel keeps a mapping and to retire
the mapped extent when the kernel removes it. The proof takes the actual
kernel result and the corresponding reached MIR continuation. The
solo-thread stable-rights update follows from the no-spawn source fact
and an in-kernel task. No instruction is executing during that update.
The existing x86 release proof calls the same renewal function.

The x86 initial process proof now uses a width-parametric construction of
the initial CoreAt. The ELF boot proof can supply the same initial-memory
witness to build the host reservation chart for that state. The stock
whole-program proof still uses the 4 KiB dispatcher. The 64 KiB proof
needs the remaining reached transitions, binding of the whole-release
source verdict, and a complete path from the frozen ELF entry.

### Return the reservation chart from every map progress transition

Reservation changes the budget and spare without changing the sharing
state. On refusal, thread renewal preserves the ownership chart and
adding the refusal event changes only the trace. Grant returns the
new extent as before. The shared map dispatcher now returns the chart
for all three transitions, making it available for the following
release, remap or allocator call.

### Prepare the same source entry with either host's linked runtime

The shared startup builds the source protocol, main-thread entry
invariant and initial reservation chart from the loaded memory and
linked stubs. Its stub contract carries the actual host page width.
The existing x86 process theorem invokes this startup at 4 KiB and
provides the page equality locally to its legacy settlement path.
For whole mappings the shared host proof derives unmap alignment
from the reached MIR provenance and the current reservation chart.

The frozen ARM executable's MIR was linked under the existing shared
64-bit little-endian source profile, called x86_64 in the compiler.
The ARM convention defines its MIR profile to be that same value.
AArch64 instruction semantics and 64 KiB host reservations use the
separate native processor and mapping interfaces. The prepared entry
still needs linked function and runtime certificates for the full ELF
and a 64 KiB transition proof from that entry.

### Bind runtime symbols and use source reachability at a call

The shared planner accepts either a routine behavior proof or proof
that its source operation is unreachable. It discharges the latter
from the current MIR thread and the reached-state invariant before
the kernel call. The existing strict x86 stubs enter this interface
through a wrapper that forwards their behavior proofs.

The frozen ELF still contains __rt_spawn at 0x410660, along with the
checked map, unmap, remap, wait, wake, read, write and report entries.
The source evidence excludes use of the spawn stub when the linked
source agrees with the exact captured optimized MIR. Exclusion of
every native thread-creation attempt additionally requires the
reached Linux instruction and syscall proof.

### Frozen memory routines, source projection and native thread prefixes

The linked unmap and remap entries use the same frozen image and the
existing runtime refinement. The checker reads 6 unmap words and 25
remap words from the executable and binds their syscall instructions to
the entry symbols. The routines have checked argument, exit and reply
relations under the recorded caller-entry and kernel premises. The
allocator proof still needs to discharge those premises on reached paths.

The original source verdict and the ARM capture agree on all 54 static
definitions and 2,628 lookups across 657 selected names in a separate
both-kernel replay. The checked static visibility rule retains 31 of
those entries and vacates 23. The vacating proof preserves whole-release
requests, and the unused layouts fit in an 8 KiB hole. The 64 KiB loader
has writable zero cells at the proposed range [0x481000, 0x483000).
Two retained definitions have no corresponding symbol. The complete
placement and its preservation by startup are open.

A native prefix theorem excludes both Linux thread-creation syscall
numbers using the low 32 bits of x8 and proves conservation of the one
initial thread slot. It requires a simulation from the initial native
state and evidence about each reached syscall. That simulation remains
open for the whole executable, including paths containing indirect calls.

### Share pruning, prefix claims and termination across host page sizes

The compiler can use the same pruning and vacating proofs with the host
page size carried in the mapping budget. They preserve source safety and
whole-release requests, and translate both reached observations and fair
behaviors back to the earlier MIR. The 4 KiB x86 entry points use the
same proofs.

The Linux claim adapter uses those observations to recover the source
contract at each prefix. It reuses the source termination proof for fair
behaviors under the contract's returned-call and finite-call assumptions.
The shared source adapter specializes the verdict to a permitted input and
carries the result through the checked static vacating. It takes equality
of the pruned program with the captured static projection as a premise.

The placement of all retained objects, optimizer certificates, the
native simulation for all reached paths, and the perturbed rebuild
remain open.

### Check the linked mmap request and successful return

The shared map request proof now uses only the instructions it executes.
It reaches the actual frozen mmap service and asks for max(1, size) for
a typed Rattle call with size in x9. The nine words through the syscall
are checked against the linked image. The proof is independent of the
TLS data and slots used by the refusal path.

The four words after the syscall are also checked. On a successful
kernel reply, the routine returns to x30 with the address bits in x9,
and preserves SP and the saved registers. The mapping refusal path still
needs the frozen slot and TLS premises and a proof of their effects.
