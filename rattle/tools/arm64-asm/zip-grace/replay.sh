#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
set -eu

prepare_only=0
if [ "${1:-}" = --prepare-only ]; then
    prepare_only=1
    shift
fi
if [ "$#" -ne 2 ]; then
    echo "Usage: sh $0 [--prepare-only] PR30_SOURCE_DIRECTORY DECOMPRESS_ELF" >&2
    exit 2
fi

bundle=$(CDPATH='' cd "$(dirname "$0")" && pwd)
source=$(CDPATH='' cd "$1" && pwd)
elf=$(realpath "$2")
expected=3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866
printf '%s  %s\n' "$expected" "$elf" | sha256sum --check --status

cd "$source"
if [ -e elf-raw ] || [ -e rattle/tools/arm64-asm/proofs/zip-argjoin-check ]; then
    echo 'Use a fresh copy of the pinned PR 30 source for every replay.' >&2
    exit 1
fi
patch --batch --forward --fuzz=0 -p1 < "$bundle/stdin-and-page64-map-transitions.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/stack-probe.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/auxv.patch"
cp -R "$bundle/elf-raw" elf-raw
cp -R "$bundle/proofs/." rattle/tools/arm64-asm/proofs/
patch --batch --forward --fuzz=0 -p1 < "$bundle/spanning-probe.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/extended-register-symbolic-proof.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/allocator-symbolic-arithmetic.patch"
python3 -B rattle/tools/arm64-asm/proofs/zip-process-early-prefix-check/build-prefix.py
python3 -B rattle/tools/arm64-asm/proofs/zip-deterministic-prefix-check/generate.py
python3 -B "$bundle/pack-elf.py" "$elf" > elf-raw/src/Raw.antt
python3 -B "$bundle/decoder/fixture/quote-main-prefix.py" \
    "$bundle/decoder/fixture/decompress.mir.gz" \
    --check "$bundle/proofs/zip-main-mir-prefix-check/src/Captured.antt"
python3 -B "$bundle/decoder/fixture/check-allocator.py" \
    "$bundle/decoder/fixture/decompress.mir.gz" \
    "$bundle/proofs/zip-first-allocator-check"
python3 -B "$bundle/decoder/fixture/quote-take.py" "$bundle/decoder/fixture/decompress.mir.gz" \
    --check "$bundle/proofs/zip-allocator-mir-check/src/Capture.antt"
python3 -B "$bundle/decoder/fixture/quote-keep.py" "$bundle/decoder/fixture/decompress.mir.gz" \
    --check "$bundle/proofs/zip-keep-mir-check/src/Capture.antt"
python3 -B "$bundle/decoder/fixture/quote-map.py" "$bundle/decoder/fixture/decompress.mir.gz" \
    --check "$bundle/proofs/zip-map-mir-check/src/Capture.antt"
python3 -B "$bundle/decoder/fixture/quote-pointer-tail.py" \
    "$bundle/proofs/zip-map-mir-check/src/Capture.antt" |
    cmp - "$bundle/proofs/zip-map-pointer-tail-check/src/Quote.antt"
python3 -B "$bundle/decoder/fixture/quote-map-success.py" \
    "$bundle/proofs/zip-map-mir-check/src/Capture.antt" |
    cmp - "$bundle/proofs/zip-map-full-mir-check/src/Quote.antt"
python3 -B "$bundle/decoder/fixture/quote-main-read.py" "$bundle/decoder/fixture/decompress.mir.gz" |
    cmp - "$bundle/proofs/zip-main-read-mir-check/src/Types.antt"
python3 -B "$bundle/decoder/fixture/check-growth-quote.py" "$bundle/decoder/fixture/decompress.mir.gz" \
    "$bundle/proofs/zip-main-read-mir-check/src/Growth/ZeroTypes.antt"
python3 -B "$bundle/decoder/fixture/check-release-quote.py" "$bundle/decoder/fixture/decompress.mir.gz"
python3 -B "$bundle/decoder/fixture/quote-give-back.py" "$bundle/decoder/fixture/decompress.mir.gz" \
    --check "$bundle/proofs/zip-main-read-mir-check/src/Release/GiveBack.antt"
python3 -B "$bundle/decoder/fixture/check-eof-quote.py" "$bundle/decoder/fixture/decompress.mir.gz"
python3 -B "$bundle/decoder/fixture/quote-decoder-front.py" "$bundle/decoder/fixture/decompress.mir.gz" |
    cmp - "$bundle/proofs/zip-main-read-mir-check/src/DecoderAlloc/Types.antt"
python3 -B "$bundle/decoder/fixture/quote-take-zeroed.py" "$bundle/decoder/fixture/decompress.mir.gz" \
    --check "$bundle/proofs/zip-main-read-mir-check/src/DecoderAlloc/TakeZeroed.antt"
python3 -B "$bundle/decoder/fixture/quote-stored.py" "$bundle/decoder/fixture/decompress.mir.gz" \
    --check "$bundle/proofs/zip-main-read-mir-check/src/DecoderStored/Quote.antt"
python3 -B "$bundle/decoder/fixture/quote-second-stored.py" "$bundle/decoder/fixture/decompress.mir.gz" \
    --check "$bundle/proofs/zip-main-read-mir-check/src/DecoderSecondStored/Quote.antt"
python3 -B "$bundle/decoder/fixture/quote-all-stored.py" "$bundle/decoder/fixture/decompress.mir.gz" \
    --check "$bundle/proofs/zip-main-read-mir-check/src/DecoderAllStored/Quote.antt"
python3 -B "$bundle/decoder/fixture/quote-table-new.py" "$bundle/decoder/fixture/decompress.mir.gz" \
    --check "$bundle/proofs/zip-checksum-block-check/src/TableNewMir.antt"
python3 -B "$bundle/decoder/fixture/quote-symbols-first.py" "$bundle/decoder/fixture/decompress.mir.gz" \
    --check "$bundle/proofs/zip-symbols-mir-check/src/FixedSymbolsMirQuote.antt"
python3 -B "$bundle/decoder/fixture/quote-table-layout.py" "$bundle/decoder/fixture/table-layout.txt" \
    --check "$bundle/proofs/zip-checksum-block-check/src/TableNewTypes.antt"
cmp "$bundle/proofs/zip-checksum-block-check/src/TableNewTypes.antt" \
    "$bundle/proofs/zip-symbols-mir-check/src/TableNewTypes.antt"
bash rattle/bootstrap/mounts/generate.sh
python3 -B "$bundle/proofs/zip-checksum-block-check/prepare-math.py" "$source" \
    "$source/rattle/tools/arm64-asm/proofs/zip-checksum-math"

# Make the decoder's existing copy proof available against the same ELF
# and model used by the runtime proof.
copy_projects="$source/zip-growth-copy/projects"
mkdir -p "$copy_projects"
ln -s "$source" "$source/zip-growth-copy/proof-base"
for project in copy fill lowering bindings near one repeat sites; do
    cp -R "$bundle/decoder/projects/$project" "$copy_projects/$project"
done
mv "$copy_projects/lowering" "$copy_projects/check-lowering"
mv "$copy_projects/bindings" "$copy_projects/check-bindings"
sed -i -e 's@"../../../../../arm64-model/@"../../proof-base/arm64-model/@g' \
    -e 's@"../../../../compiler/@"../../proof-base/rattle/compiler/@g' \
    -e 's@"../../../../antt/@"../../proof-base/rattle/antt/@g' \
    -e 's@"../../../../logic/@"../../proof-base/rattle/logic/@g' \
    -e 's@"../mir"@"../../proof-base/rattle/tools/arm64-asm/proofs/mir"@' \
    "$copy_projects/check-lowering/antt-project.json"
sed -i 's@"../lowering"@"../check-lowering"@' "$copy_projects/check-bindings/antt-project.json"
for project in copy fill check-bindings near one repeat sites; do
    sed -i 's@"../../elf"@"../../proof-base/elf-raw"@' "$copy_projects/$project/antt-project.json"
done

if [ "$prepare_only" -eq 1 ]; then
    exit 0
fi

if [ -n "${ANTT_CACHE_DIR:-}" ]; then
    mkdir -p "$ANTT_CACHE_DIR"
    cache=$(realpath "$ANTT_CACHE_DIR")
else
    cache=$(mktemp -d)
    trap 'rm -rf "$cache"' EXIT
fi
ANTT_CACHE_DIR="$cache"
export ANTT_CACHE_DIR
jobs=${ANTT_JOBS:-4}
for project in refinement zip-argv-memory-check zip-launch-first-call-check \
    zip-probe-span-check zip-process-early-prefix-check zip-main-mir-prefix-check \
    zip-first-allocator-check zip-allocator-mir-check zip-after-first-allocator-check \
    zip-null-keep-check zip-keep-bridge-check zip-map-success-bridge-check zip-map-full-mir-check \
    zip-heap-map-frame-check zip-map-live-gate-check zip-deterministic-prefix-check \
    zip-exit-check zip-svc-check zip-return-slot-syscalls-check zip-link-register-check zip-read-args-check \
    zip-write-call-check zip-heap-map-refusal-scan-check zip-main-read-mir-check \
    zip-growth-alloc-check zip-growth-map-body-check zip-nonnull-keep-check zip-large-cache-take-check \
    zip-decoder-native-alloc-check zip-decoder-stored-setup-check zip-growth-prefix-copy-check \
    zip-decoder-stored-resume-check zip-decoder-stored-append-check \
    zip-decoder-stored-backedge-check zip-checksum-block-check zip-symbols-mir-check; do
    (
        cd "rattle/tools/arm64-asm/proofs/$project"
        antt check -j "$jobs" src
    )
done
antt-core --kernel both -j "$jobs" --allow-native-ext nat,char,string \
    --show ZipGraceMainMirPrefix.Process.process_with_source \
    --show ZipGraceAllocatorMir.Pair.process_launch_paired_allocator_return \
    --show ZipGraceKeepBridge.process_launch_paired_keep_return_or_traps \
    --show ZipGraceMapBridge.process_launch_paired_mmap_or_traps \
    --show ZipGraceMapSuccessBridge.process_launch_paired_mmap_return_or_traps \
    --show ZipGraceMapLiveGate.process_launch_pairs_input_allocation \
    --show ZipGraceHeapMapFrame.ReadPath.launch_with_first_read_reply \
    --show ZipGraceHeapMapFrame.ReadPath.launch_first_eof_enters_decoder \
    --show ZipGraceHeapMapFrame.ReadPath.short_first_reply_requests_again \
    --show ZipGraceHeapMapFrame.ReadPath.short_read_then_eof_enters_decoder \
    --show ZipGraceMainReadMir.Pair.first_requests_agree \
    --show ZipGraceMainReadMir.Success.receives_positive_read \
    --show ZipGraceHeapMapFrame.ReadPath.full_first_reply_requests_growth \
    --show ZipGraceHeapMapFrame.ReadPath.full_first_reply_restores_vector \
    --show ZipGraceReadArgs.Growth.cache_miss_calls_zeroed \
    --show ZipGraceReadArgs.GrowthCopy.successful_growth_calls_copy \
    --show ZipGraceReadArgs.GrowthInstall.replacement_vector_requests_read \
    --show ZipGraceGrowthAlloc.Process.process_rt_f11_maps_growth \
    --show ZipGraceGrowthAlloc.Return.returns_zeroed_allocation \
    --show ZipGraceGrowthMapBody.Main.process_growth_allocation_returns_to_main \
    --show ZipGraceGrowthPrefixCopy.copies_initialized_prefix \
    --show ZipGraceGrowthPrefixCopy.copies_prefix_and_calls_cache \
    --show ZipGraceGrowthPrefixCopy.process_allocates_and_copies_prefix \
    --show ZipGraceNonnullKeep.Outer.process_returns_through_give_back \
    --show ZipGraceGrowthPrefixCopy.CacheRead.copies_releases_and_requests_second_read \
    --show ZipGraceLargeCacheTake.Main.process_take_and_keep_return_to_miss \
    --show ZipGraceGrowthPrefixCopy.CacheMiss.process_large_miss_enters_zeroed \
    --show ZipGraceGrowthPrefixCopy.CacheRead.process_grows_and_requests_second_read \
    --show ZipGraceGrowthPrefixCopy.CacheMiss.process_cache_miss_and_growth_enters_decoder \
    --show ZipGraceGrowthPrefixCopy.SizedGrowth.process_full_vector_grows_into_decoder \
    --show ZipGraceGrowthPrefixCopy.SizedGrowth.process_full_first_reply_grows_into_decoder \
    --show ZipGraceGrowthPrefixCopy.Pair.process_paired_second_read \
    --show ZipGraceGrowthPrefixCopy.FirstReply.process_launch_full_growth \
    --show ZipGraceDecoderNativeAlloc.Linked.sized_decoder_entry \
    --show ZipGraceDecoderNativeAlloc.Process.process_decoder_allocates \
    --show ZipGraceGrowthPrefixCopy.DecoderAlloc.launch_continues_through_decoder_allocation \
    --show ZipGraceHeapMapFrame.RepeatPath.repeated_reads_enter_decoder \
    --show ZipGraceDecoderStoredSetup.Path.process_calls_stored_copy \
    --show ZipGraceGrowthPrefixCopy.StoredCopy.copies_first_stored_block \
    --show ZipGraceGrowthPrefixCopy.StoredFrame.preserve_stored_frame \
    --show ZipGraceGrowthPrefixCopy.LaunchStored.launch_copies_first_stored_block \
    --show ZipGraceDecoderStoredResume.Second.process_calls_second_stored_copy \
    --show ZipGraceDecoderStoredResume.Chain.first_copy_reaches_second_copy \
    --show ZipGraceDecoderStoredResume.FromLaunch.launch_reaches_second_stored_copy \
    --show ZipGraceDecoderStoredAppend.process_copy_appends \
    --show ZipGraceDecoderStoredAppend.first_two_stored_blocks_return \
    --show ZipGraceDecoderStoredAppend.FromLaunch.launch_returns_from_two_stored_copies \
    --show ZipGraceMainReadMir.DecoderAlloc.Drive.through_allocator_return \
    --show ZipGraceMainReadMir.DecoderAlloc.Drive.preserves_input \
    --show ZipGraceMainReadMir.DecoderAlloc.Output.zero_output_byte \
    --show ZipGraceMainReadMir.DecoderStored.Run.reaches_copy_source \
    --show ZipGraceMainReadMir.DecoderStored.Run.reaches_copy_destination \
    --show ZipGraceMainReadMir.DecoderStored.Run.writes_first_block \
    --show ZipGraceMainReadMir.DecoderStored.Run.bulk_stores_wire_bytes \
    --show ZipGraceMainReadMir.DecoderStored.Run.copied_byte \
    --show ZipGraceMainReadMir.DecoderStored.Run.copying_preserves_input \
    --show ZipGraceGrowthPrefixCopy.PairEof.pairs_observed_decoder_entry \
    --show ZipGraceHeapMapFrame.ReadPath.full_reply_continuity \
    --show GraceZipWholeSvc.History.one_thread_at_every_launch_split \
    --show ZipGraceMainReadMir.Eof.Drive.growth_to_decode \
    --show ZipGraceMainReadMir.Eof.Checked.decoder_prefix_readable \
    --show ZipGraceMainReadMir.Eof.Pair.enters_registered_decoder \
    --show ZipGraceMainReadMir.Relocate.Trace.traced_source_steps \
    --show ZipGraceMainReadMir.Relocate.Native.pending_read_addresses_agree \
    --show ZipGraceMainReadMir.Relocate.Native.prefix_agrees_at_native_request \
    --show ZipGraceReadArgs.GrowthRelease.releases_old_prefix_buffer \
    --show ZipGraceReadArgs.GrowthGiveBack.give_back_calls_keep \
    --show ZipGraceMainReadMir.Growth.Main.after_exact_full_reply \
    --show ZipGraceMainReadMir.Growth.Copy.copies_first_input \
    --show ZipGraceMainReadMir.Growth.Copy.installs_grown_vector \
    --show ZipGraceMainReadMir.Growth.Second.installed_vector_requests_second_read \
    --show ZipGraceMainReadMir.Release.Checked.process_steps \
    --show ZipGraceMainReadMir.Release.Checked.prefix_has_original_bytes \
    --show ZipGraceMainReadMir.Release.Checked.second_read_suffix_accessible \
    --show ZipGraceReadArgs.Process.appends_read_reply \
    --show ZipGraceWriteCall.Process.process_requests_stdout \
    --show ZipGraceWriteCall.Process.process_resumes_stdout \
    --show ZipGraceHeapMapRefusalScan.LaunchRetry.launch_two_refusals_or_startup_traps \
    --show ZipGraceRunnerPrefix.launch_runner_first_iteration_without_retry \
    --show ZipGraceExit.exits_from_main \
    --show GraceZipWholeSvc.Single.single_from_launch \
    --show GraceZipWholeSvc.History.one_thread_at_every_split \
    --show GraceZipReturnSlotSyscalls.Connect.returns_after_saved_pair \
    --show ZipGraceReadArgs.Process.process_eof_calls_decoder \
    --show ZipGraceReadArgs.AllocationAbort.allocation_failure_traps \
    --show ZipGraceReadArgs.DecodeMir.paired_decode_call \
    --show ZipGraceReadArgs.DecodeSizeMir.paired_decoder_first_allocation \
    --show ZipGraceReadArgs.DecodeSizeMir.source_calls_sized_allocator \
    --show ZipGraceGrowthPrefixCopy.PairStored.first_copy_bytes_agree \
    --show ZipGraceMainReadMir.DecoderSecondStored.Run.next_stored_iteration \
    --show ZipGraceMainReadMir.DecoderSecondStored.Run.stores_both_blocks \
    --show ZipGraceMainReadMir.DecoderAllStored.Run.completes_stored_loop \
    --show ZipGraceMainReadMir.DecoderAllStored.Run.mapped_output_at_checksum \
    --show ZipGraceMainReadMir.DecoderAllStored.Trace.each_cursor_reaches_its_copy \
    --show ZipGraceMainReadMir.DecoderAllStored.Trace.final_flag_steps \
    --show ZipGraceMainReadMir.DecoderAllStored.Intervals.block_bytes_follow_input \
    --show ZipGraceDecoderStoredBackedge.process_advances_stored_cursors \
    --show ZipGraceDecoderStoredBackedge.Twice.process_second_copy_reaches_loop \
    --show ZipGraceDecoderStoredBackedge.Final.process_final_copy_reaches_trailer \
    --show ZipGraceChecksumBlock.Tail.tail_adds_byte \
    --show ZipGraceChecksumBlock.ColumnGuard.column_checks_width \
    --show ZipGraceChecksumBlock.CheckedColumn.executes_column \
    --show ZipGraceChecksumBlock.Columns.column_loop_exits \
    --show ZipGraceChecksumBlock.Pack.scalar_tail_packs \
    --show ZipGraceChecksumBlock.Block.checksum_block_correct \
    --show ZipGraceChecksumBlock.AdlerGuard.selects_checksum_chunk \
    --show ZipGraceChecksumBlock.AdlerIteration.adler_iteration \
    --show ZipGraceChecksumBlock.AdlerSpec.chunk_sums \
    --show ZipGraceChecksumBlock.AdlerLoop.adler_loop \
    --show ZipGraceChecksumBlock.AdlerInit.initializes_checksum \
    --show ZipGraceChecksumBlock.AdlerTrailerEntry.computes_output_checksum \
    --show ZipGraceChecksumBlock.AdlerPack.packs_adler \
    --show ZipGraceChecksumBlock.AdlerTrailerEntry.prepares_adler_trailer \
    --show ZipGraceChecksumBlock.CompareLoad.reads_comparison_byte \
    --show ZipGraceChecksumBlock.CompareBranch.branches_on_compared_bytes \
    --show ZipGraceChecksumBlock.CompareEqual.advances_equal_comparison \
    --show ZipGraceChecksumBlock.CompareMismatch.returns_nonzero_on_mismatch \
    --show ZipGraceChecksumBlock.CompareCall.comparison_returns \
    --show ZipGraceChecksumBlock.CompareLoop.compares_nonempty_windows \
    --show ZipGraceChecksumBlock.TrailerCompare.compares_four_trailer_bytes \
    --show ZipGraceChecksumBlock.TrailerLength.checks_trailer_length \
    --show ZipGraceChecksumBlock.TrailerCompareResult.records_trailer_comparison \
    --show ZipGraceChecksumBlock.TrailerDecision.sets_decoder_result \
    --show ZipGraceChecksumBlock.TrailerValidate.validates_prepared_trailer \
    --show ZipGraceChecksumBlock.TrailerRepeat.prepares_trailer_zero_word \
    --show ZipGraceChecksumBlock.TrailerScratchWord.writes_packed_scratch_word \
    --show ZipGraceChecksumBlock.TrailerEndian.selects_little_endian \
    --show ZipGraceChecksumBlock.TrailerExpected.stores_expected_comparison_word \
    --show ZipGraceChecksumBlock.TrailerSetup.connects_packed_adler_to_comparison \
    --show ZipGraceChecksumBlock.TrailerWords.four_bytes_equal_word \
    --show ZipGraceChecksumBlock.TrailerComplete.validates_output_checksum \
    --show ZipGraceChecksumBlock.DecoderDecisionDispatch.dispatches_decoder_result \
    --show ZipGraceChecksumBlock.DecoderResultVector.assembles_successful_vector \
    --show ZipGraceChecksumBlock.DecoderResultStore.stores_caller_vector \
    --show ZipGraceChecksumBlock.DecoderReturn.returns_from_decoder \
    --show ZipGraceChecksumBlock.DecoderSuccessReturn.returns_success_vector \
    --show ZipGraceChecksumBlock.DecoderSuccessLength.chooses_success_length \
    --show ZipGraceChecksumBlock.DecoderSuccessfulTail.returns_tagged_success \
    --show ZipGraceChecksumBlock.DecoderVerifiedReturn.returns_verified_output \
    --show ZipGraceChecksumBlock.DecoderVerifiedReturn.process_returns_verified_output \
    --show ZipGraceChecksumBlock.DecoderErrorRelease.prepares_error_release \
    --show ZipGraceChecksumBlock.MainDecoderResult.prepares_main_output_slice \
    --show ZipGraceChecksumBlock.MainOutputGuard.guards_main_output \
    --show ZipGraceChecksumBlock.MainStdoutRequest.requests_returned_bytes \
    --show ZipGraceChecksumBlock.DecoderStdout.process_requests_decoded_stdout \
    --show ZipGraceChecksumBlock.MainWriteResult.handles_write_result \
    --show ZipGraceChecksumBlock.MainWriteResume.applies_stdout_reply \
    --show ZipGraceChecksumBlock.MainStdoutProgress.nonempty_reply_progress \
    --show ZipGraceChecksumBlock.MainStdoutIteration.prepares_output_iteration \
    --show ZipGraceChecksumBlock.MainStdoutIteration.skips_empty_output \
    --show ZipGraceChecksumBlock.MainStdoutStep.completes_output_iteration \
    --show ZipGraceChecksumBlock.MainStdoutLoop.drains_stdout \
    --show ZipGraceChecksumBlock.MainReturnedOutput.pure_keeps_os \
    --show ZipGraceChecksumBlock.MainReturnedOutput.drains_returned_vector \
    --show ZipGraceChecksumBlock.DecoderDrain.drains_decoded_output \
    --show ZipGraceChecksumBlock.MainCleanup.prepares_drop \
    --show ZipGraceChecksumBlock.MainExitStatus.writes_success_status \
    --show ZipGraceChecksumBlock.MainExitStatus.loads_exit_status \
    --show ZipGraceChecksumBlock.MainEpilogue.returns_from_main \
    --show ZipGraceChecksumBlock.MainFinish.finishes_from_status \
    --show ZipGraceExit.process_exits_from_main \
    --show ZipGraceChecksumBlock.LargeGiveBack.large_give_back_calls_keep \
    --show ZipGraceChecksumBlock.GiveBackExit.returns_from_give_back \
    --show ZipGraceChecksumBlock.KeepSwap.prepares_swap \
    --show ZipGraceChecksumBlock.KeepSwap.swaps_cache_word \
    --show ZipGraceChecksumBlock.KeepScan.scans_one_cell \
    --show ZipGraceChecksumBlock.KeepAdvance.advances_scan \
    --show ZipGraceChecksumBlock.KeepLoop.steps_cache_loop \
    --show ZipGraceChecksumBlock.KeepLoop.runs_cache_scan \
    --show ZipGraceChecksumBlock.KeepLoop.cache_scan_preserves \
    --show ZipGraceChecksumBlock.KeepEviction.selects_eviction \
    --show ZipGraceChecksumBlock.KeepExit.returns_from_keep \
    --show ZipGraceChecksumBlock.KeepNoEviction.returns_after_cache_insert \
    --show ZipGraceChecksumBlock.KeepSize.selects_cache_size \
    --show ZipGraceChecksumBlock.KeepBandInputs.prepares_band_input \
    --show ZipGraceChecksumBlock.KeepUnmapStub.reaches_munmap \
    --show ZipGraceChecksumBlock.KeepUnmapStub.unmaps_pages \
    --show ZipGraceChecksumBlock.KeepUnmapStub.returns_from_munmap \
    --show ZipGraceChecksumBlock.KeepUnmapStub.process_unmaps_and_returns \
    --show ZipGraceChecksumBlock.KeepUnmapHeader.addresses_first_header_word \
    --show ZipGraceChecksumBlock.KeepUnmapHeader.addresses_second_header_word \
    --show ZipGraceChecksumBlock.KeepUnmapLoad.loads_header_word \
    --show ZipGraceChecksumBlock.KeepUnmapArgs.calls_unmap_with_header \
    --show ZipGraceChecksumBlock.KeepUnmapMetadata.prepares_metadata_unmap \
    --show ZipGraceChecksumBlock.KeepUnmapMetadata.unmaps_displaced_allocation \
    --show ZipGraceChecksumBlock.KeepDisplaced.disposes_cache_displacement \
    --show ZipGraceChecksumBlock.KeepDisplaced.returns_after_cache_displacement \
    --show ZipGraceChecksumBlock.KeepBandGate.tests_cache_band \
    --show ZipGraceChecksumBlock.KeepBandLeaf.installs_cache_band \
    --show ZipGraceChecksumBlock.KeepBandTree.runs_band_tree \
    --show ZipGraceChecksumBlock.KeepBandTree.upper_tree \
    --show ZipGraceChecksumBlock.KeepBandTree.lower_tree \
    --show ZipGraceChecksumBlock.KeepBandHead.tests_zero_or_one \
    --show ZipGraceChecksumBlock.KeepBandClassify.classifies_band \
    --show ZipGraceChecksumBlock.KeepBandEntry.prepares_scanning \
    --show ZipGraceChecksumBlock.KeepBandEntry.sizes_and_prepares_scan \
    --show ZipGraceChecksumBlock.KeepEntry.enters_keep \
    --show ZipGraceChecksumBlock.KeepControls.reaches_keep_header \
    --show ZipGraceChecksumBlock.KeepExtent.reads_keep_extent \
    --show ZipGraceChecksumBlock.KeepHeaderToScan.reaches_scan_from_controls \
    --show ZipGraceChecksumBlock.KeepStartScan.starts_cache_scan \
    --show ZipGraceChecksumBlock.KeepAbsorbed.keeps_without_displacement \
    --show ZipGraceChecksumBlock.KeepAbsorbed.keeps_with_displacement \
    --show ZipGraceChecksumBlock.LargeDropReturn.drops_large_without_displacement \
    --show ZipGraceChecksumBlock.LargeDropReturn.drops_large_with_displacement \
    --show ZipGraceChecksumBlock.LargeDropReturn.drops_large \
    --show ZipGraceChecksumBlock.MainDropLarge.large_main_release \
    --show ZipGraceChecksumBlock.MainDropLarge.empty_main_release \
    --show ZipGraceChecksumBlock.MainDropFinish.releases_and_exits_from \
    --show ZipGraceChecksumBlock.MainDropFinish.finishes_after_stdout \
    --show ZipGraceChecksumBlock.MainDropFinish.finishes_after_stdout_with \
    --show ZipGraceChecksumBlock.DecoderExit.cleanup_saved_frame \
    --show ZipGraceChecksumBlock.DecoderExit.exits_after_verified_trailer \
    --show ZipGraceChecksumBlock.LargeGiveBack.small_give_back_reaches_tls \
    --show ZipGraceChecksumBlock.SmallCache.dispatches_small_cache \
    --show ZipGraceChecksumBlock.SmallCache.routes_small_release \
    --show ZipGraceChecksumBlock.SmallReleaseCalls.calls_empty_bin \
    --show ZipGraceChecksumBlock.SmallReleaseCalls.calls_remote_bin \
    --show ZipGraceChecksumBlock.SmallReleaseExit.returns_after_small_release \
    --show ZipGraceChecksumBlock.SmallReleaseCount.updates_local_count \
    --show ZipGraceChecksumBlock.SmallReleaseCount.tests_local_count \
    --show ZipGraceChecksumBlock.SmallReleaseCount.decrements_and_dispatches \
    --show ZipGraceChecksumBlock.SmallReleaseList.links_local_block \
    --show ZipGraceChecksumBlock.SmallReleaseList.updates_local_bin \
    --show ZipGraceChecksumBlock.SmallReleaseList.locally_releases_and_returns \
    --show ZipGraceChecksumBlock.SmallReleaseGate.prepares_bin_owner_read \
    --show ZipGraceChecksumBlock.SmallReleaseGate.acquires_bin_owner \
    --show ZipGraceChecksumBlock.SmallReleaseGate.compares_bin_owner \
    --show ZipGraceChecksumBlock.SmallReleaseGate.tests_bin_flag \
    --show ZipGraceChecksumBlock.SmallReleaseGate.selects_local_bin \
    --show ZipGraceChecksumBlock.SmallReleaseGate.prepares_and_checks_bin \
    --show ZipGraceChecksumBlock.SmallLocalRelease.returns_from_local_bin \
    --show ZipGraceChecksumBlock.SmallBinAddress.prepares_slab_lookup \
    --show ZipGraceChecksumBlock.SmallBinAddress.calculates_small_bin \
    --show ZipGraceChecksumBlock.SmallBinAddress.finds_small_bin \
    --show ZipGraceChecksumBlock.SmallAllocationRoute.reaches_initialized_bin \
    --show ZipGraceChecksumBlock.SmallLocalRelease.returns_from_small_local_release \
    --show ZipGraceChecksumBlock.MainDropSmall.small_local_main_release \
    --show ZipGraceChecksumBlock.KeepControlCAS.clears_control_if_equal \
    --show ZipGraceChecksumBlock.KeepControlBranch.prepares_control_cas \
    --show ZipGraceChecksumBlock.KeepControlBranch.continues_after_control_cas \
    --show ZipGraceChecksumBlock.KeepControlBranch.updates_keep_control \
    --show ZipGraceChecksumBlock.KeepControlCompare.selects_control_update \
    --show ZipGraceChecksumBlock.KeepControlCompare.processes_control_match \
    --show ZipGraceChecksumBlock.KeepControlLoads.loads_first_keep_control \
    --show ZipGraceChecksumBlock.KeepControlLoads.loads_second_keep_control \
    --show ZipGraceChecksumBlock.KeepControlLoads.runs_first_keep_control \
    --show ZipGraceChecksumBlock.KeepControlLoads.runs_second_keep_control \
    --show ZipGraceChecksumBlock.KeepControlPair.checks_both_keep_controls \
    --show ZipGraceChecksumBlock.KeepControlPair.continues_nonzero_pointer \
    --show ZipGraceChecksumBlock.KeepHeaderToScan.continues_scan_from_header \
    --show ZipGraceChecksumBlock.KeepControlsToScan.reaches_scan_after_both_controls \
    --show ZipGraceChecksumBlock.KeepEntryWithControls.starts_scan_with_matching_controls \
    --show ZipGraceChecksumBlock.KeepFinishWithControls.keeps_after_controls_without_displacement \
    --show ZipGraceChecksumBlock.KeepFinishWithControls.keeps_after_controls_with_displacement \
    --show ZipGraceChecksumBlock.KeepFinishWithControls.keeps_after_controls \
    --show ZipGraceChecksumBlock.LargeReleaseWithControls.drops_large_with_controls \
    --show ZipGraceChecksumBlock.MainLargeReleaseWithControls.large_main_release_with_controls \
    --show ZipGraceChecksumBlock.StoredRefillEntry.prepares_fast_refill \
    --show ZipGraceChecksumBlock.StoredRefillEntry.reads_fast_refill_first_byte \
    --show ZipGraceChecksumBlock.StoredRefillEntry.commits_empty_fast_refill \
    --show ZipGraceChecksumBlock.StoredRefillEntry.takes_short_refill \
    --show ZipGraceChecksumBlock.StoredRefillShort.calls_short_refill \
    --show ZipGraceChecksumBlock.StoredRefillShort.enters_short_refill \
    --show ZipGraceChecksumBlock.StoredRefillWord.reads_fast_refill_word \
    --show ZipGraceChecksumBlock.StoredRefillWord.refills_empty_reservoir \
    --show ZipGraceChecksumBlock.StoredRefillState.commits_fast_refill \
    --show ZipGraceChecksumBlock.StoredRefillState.refills_fast \
    --show ZipGraceChecksumBlock.StoredRefillContract.preserves_bit_reader \
    --show ZipGraceChecksumBlock.StoredRefillContract.fast_refill_keeps_bit_reader \
    --show ZipGraceChecksumBlock.ShortRefillHelper.enters_short_helper \
    --show ZipGraceChecksumBlock.ShortRefillRepeat.calls_zero_tail \
    --show ZipGraceChecksumBlock.ShortRefillRepeat.zeroes_short_scratch \
    --show ZipGraceChecksumBlock.ShortRefillRepeat.short_helper_zeroes_scratch \
    --show ZipGraceChecksumBlock.RefillProcess.process_fast_refill \
    --show ZipGraceChecksumBlock.RefillProcess.process_zeroes_short_scratch \
    --show ZipGraceChecksumBlock.RefillJoin.enters_block_header \
    --show ZipGraceChecksumBlock.DecodeBlockHeader.decodes_block_header \
    --show ZipGraceChecksumBlock.HeaderDispatch.dispatches_block_type \
    --show ZipGraceChecksumBlock.HeaderDispatch.marks_reserved_error \
    --show ZipGraceChecksumBlock.JoinedBlockHeader.fast_refill_decodes_header \
    --show ZipGraceChecksumBlock.JoinedBlockHeader.fast_refill_dispatches \
    --show ZipGraceChecksumBlock.StoredLengthEntry.reaches_stored_length \
    --show ZipGraceChecksumBlock.StoredLengthReads.reads_stored_len \
    --show ZipGraceChecksumBlock.StoredLengthReads.reads_stored_nlen \
    --show ZipGraceChecksumBlock.StoredLengthPair.sets_up_nlen \
    --show ZipGraceChecksumBlock.StoredLengthPair.accepts_stored_lengths \
    --show ZipGraceChecksumBlock.StoredLengthPair.rejects_stored_lengths \
    --show ZipGraceChecksumBlock.StoredLengthCheck.loads_length_pair \
    --show ZipGraceChecksumBlock.StoredLengthCheck.checks_length_pair \
    --show ZipGraceChecksumBlock.StoredLengthCheck.begins_stored_block_lengths \
    --show ZipGraceChecksumBlock.StoredPayloadBounds.admits_stored_payload \
    --show ZipGraceChecksumBlock.StoredPayloadCall.calls_stored_copy \
    --show ZipGraceChecksumBlock.StoredPayloadCall.skips_zero_stored_copy \
    --show ZipGraceChecksumBlock.StoredPayloadCopy.copies_stored_payload \
    --show ZipGraceChecksumBlock.StoredPayloadComplete.stored_copy_advances_reader \
    --show ZipGraceChecksumBlock.StoredPayloadComplete.valid_stored_lengths_reach_backedge \
    --show ZipGraceChecksumBlock.StoredPayloadFinal.final_stored_payload_reaches_trailer \
    --show ZipGraceChecksumBlock.StoredPayloadEmpty.empty_stored_advances_reader \
    --show ZipGraceChecksumBlock.StoredPayloadEmpty.empty_stored_skips_copy_and_advances \
    --show ZipGraceChecksumBlock.StoredPayloadFinal.empty_final_stored_payload_reaches_trailer \
    --show ZipGraceChecksumBlock.StoredBlockContract.native_byte_position \
    --show ZipGraceChecksumBlock.StoredBlockContract.stored_native_success \
    --show ZipGraceChecksumBlock.StoredBlockContract.stored_native_short_header \
    --show ZipGraceChecksumBlock.StoredBlockContract.stored_native_bad_complement \
    --show ZipGraceChecksumBlock.StoredBlockContract.stored_native_short_payload \
    --show ZipGraceChecksumBlock.StoredBlockModel.copied_stored_block_agrees_with_parser \
    --show ZipGraceChecksumBlock.BlockHeaderContract.native_header_contract \
    --show ZipGraceChecksumBlock.JoinedBlockHeader.fast_refill_reads_codec_header \
    --show ZipGraceChecksumBlock.StoredBlockPrefix.fast_stored_prefix_checks_lengths \
    --show ZipGraceChecksumBlock.StoredBlockComplete.completes_positive_stored_block \
    --show ZipGraceChecksumBlock.StoredPayloadEmpty.valid_empty_lengths_reach_backedge \
    --show ZipGraceChecksumBlock.StoredBlockComplete.prepares_stored_payload \
    --show ZipGraceChecksumBlock.StoredBlockComplete.completes_empty_stored_block \
    --show ZipGraceChecksumBlock.StoredBlockLoop.restores_stored_refill_invariant \
    --show ZipGraceChecksumBlock.StoredPositiveLoop.positive_stored_block_reenters_refill \
    --show ZipGraceChecksumBlock.StoredBlockGeometry.empty_stored_length_cursor \
    --show ZipGraceChecksumBlock.StoredBlockGeometry.low_header_from_first_byte \
    --show ZipGraceChecksumBlock.StoredBlockGeometry.stored_kind_from_first_byte \
    --show ZipGraceChecksumBlock.StoredBlockRefinement.completed_stored_block_refines_codec \
    --show ZipGraceChecksumBlock.FixedTablesEntry.calls_fixed_table_constructor \
    --show ZipGraceChecksumBlock.FixedTableConstructor.enters_table_constructor \
    --show ZipGraceChecksumBlock.FixedTableConstructor.fixed_table_path_calls_empty_builder \
    --show ZipGraceChecksumBlock.EmptyTableBuilderEntry.enters_empty_table_builder \
    --show ZipGraceChecksumBlock.EmptyTableWeights.calls_zero_tail \
    --show ZipGraceChecksumBlock.EmptyTableWeights.zeroes_weights \
    --show ZipGraceChecksumBlock.EmptyTableWeights.builder_zeroes_weights \
    --show ZipGraceChecksumBlock.FixedTableInitialization.fixed_table_path_zeroes_weights \
    --show ZipGraceChecksumBlock.TableRepeatZero.repeat_from_zero_seed \
    --show ZipGraceChecksumBlock.TableArrayZero.finishes_zero_array \
    --show ZipGraceChecksumBlock.TableCodeArrays.zeroes_used \
    --show ZipGraceChecksumBlock.TableCodeArrays.zeroes_first \
    --show ZipGraceChecksumBlock.TableCodeArrays.zeroes_sorted \
    --show ZipGraceChecksumBlock.TableCodeArrays.zeroes_words \
    --show ZipGraceChecksumBlock.TableCodeInit.initializes_code_arrays \
    --show ZipGraceChecksumBlock.TableCodeInit.builder_initializes_code_arrays \
    --show ZipGraceChecksumBlock.FixedTableInitialization.fixed_table_builds_first_frame \
    --show ZipGraceChecksumBlock.FixedTableInitialization.fixed_table_path_initializes_code_arrays \
    --show ZipGraceChecksumBlock.TableNewMirEval.mir_initializes_arrays \
    --show ZipGraceChecksumBlock.TableArrayRefinement.scratch_arrays_match_mir \
    --show ZipGraceChecksumBlock.TableArrayRefinement.native_code_arrays_refine_mir \
    --show ZipGraceChecksumBlock.TableArrayRefinement.fixed_huffman_arrays_refine_mir \
    --show ZipGraceChecksumBlock.TableArrayCopy.copies_array \
    --show ZipGraceChecksumBlock.TableBulkCopies.calls_array_copy \
    --show ZipGraceChecksumBlock.TableBulkCopies.copies_bulk_field \
    --show ZipGraceChecksumBlock.TableInlineCopies.copies_inline_fields \
    --show ZipGraceChecksumBlock.TableInlineBytes.inline_used_bytes \
    --show ZipGraceChecksumBlock.TableInlineBytes.inline_first_bytes \
    --show ZipGraceChecksumBlock.TableInlineBytes.inline_symbols_bytes \
    --show ZipGraceChecksumBlock.TablePackCode.packs_code \
    --show ZipGraceChecksumBlock.TablePackedRefinement.packed_arrays_match_mir \
    --show ZipGraceChecksumBlock.TablePackedRefinement.assembled_code_arrays_refine_mir \
    --show ZipGraceChecksumBlock.TableStepSeed.builds_step_seed \
    --show ZipGraceChecksumBlock.TableStepRepeatCall.calls_step_repeat \
    --show ZipGraceChecksumBlock.TableStepRepeatRun.initializes_steps \
    --show ZipGraceChecksumBlock.TableStepRepeatRun.first_step_array \
    --show ZipGraceChecksumBlock.TablePatternFill.repeats_step_pattern \
    --show ZipGraceChecksumBlock.TableInnerStepSeed.builds_inner_step_seed \
    --show ZipGraceChecksumBlock.TableInnerStepRepeat.initializes_inner_step_array \
    --show ZipGraceChecksumBlock.TableOuterStepSeed.copies_outer_step_seed \
    --show ZipGraceChecksumBlock.TableOuterStepRepeat.calls_outer_step_repeat \
    --show ZipGraceChecksumBlock.TableOuterStepRepeat.initializes_outer_step_array \
    --show ZipGraceChecksumBlock.TableStepArrays.builds_step_tables \
    --show ZipGraceChecksumBlock.TableObjectCopies.calls_table_object_copy \
    --show ZipGraceChecksumBlock.TableObjectCopies.copies_table_object \
    --show ZipGraceChecksumBlock.TableReturnCopy.calls_return_copy \
    --show ZipGraceChecksumBlock.TableReturnCopy.copies_table_to_caller \
    --show ZipGraceChecksumBlock.TableEpilogue.returns_from_table_builder \
    --show ZipGraceChecksumBlock.TableReturn.returns_built_table \
    --show ZipGraceChecksumBlock.TableAssemble.assembles_table \
    --show ZipGraceChecksumBlock.TableResult.assembles_and_returns_table \
    --show ZipGraceChecksumBlock.TableBuilder.table_builder_body \
    --show ZipGraceChecksumBlock.TableBuilder.table_builder_returns \
    --show ZipGraceChecksumBlock.TableNewMirResult.checks_compiler_layouts \
    --show ZipGraceChecksumBlock.TableNewMirResult.mir_returns_table \
    --show ZipGraceChecksumBlock.TableArrayEncoding.repeated_encoding \
    --show ZipGraceChecksumBlock.TableArrayEncoding.repeated_array_layout \
    --show ZipGraceChecksumBlock.TableEntryEncoding.entry_array_encoding \
    --show ZipGraceChecksumBlock.TableEntryEncoding.inner_encoding \
    --show ZipGraceChecksumBlock.TableCodeEncoding.code_encoding \
    --show ZipGraceChecksumBlock.TableValueEncoding.table_encoding \
    --show ZipGraceChecksumBlock.TableFunctionRefinement.linked_table_builder_refines_mir \
    --show ZipGraceChecksumBlock.FixedTableFirstReturn.prepares_first_table_builder \
    --show ZipGraceChecksumBlock.FixedTableFirstReturn.fixed_branch_returns_first_table \
    --show ZipGraceChecksumBlock.FixedTableFirstReturn.process_fixed_first_table_refines_mir \
    --show ZipGraceChecksumBlock.FixedTableSecondCall.calls_second_builder \
    --show ZipGraceChecksumBlock.FixedTablePair.fixed_branch_builds_tables \
    --show ZipGraceChecksumBlock.FixedTablePair.process_fixed_branch_builds_tables \
    --show ZipGraceChecksumBlock.FixedTableStackPair.stages_fixed_tables \
    --show ZipGraceChecksumBlock.FixedTableAllocationRoute.routes_table_allocation \
    --show ZipGraceChecksumBlock.FixedArenaEntry.fallback_calls_arena \
    --show ZipGraceChecksumBlock.FixedPairAllocationEntry.stages_tables_and_routes_allocation \
    --show ZipGraceChecksumBlock.FixedPairAllocationEntry.table_miss_calls_arena \
    --show ZipGraceChecksumBlock.FixedArenaLocalOpen.opens_local_arena \
    --show ZipGraceChecksumBlock.FixedArenaSpareRoute.chooses_arena \
    --show ZipGraceChecksumBlock.FixedAllocationClass.computes_table_class \
    --show ZipGraceChecksumBlock.FixedArenaMap.reaches_arena_mmap \
    --show ZipGraceChecksumBlock.FixedArenaMap.arena_page_extent \
    --show ZipGraceChecksumBlock.FixedArenaMap.process_arena_map_success \
    --show ZipGraceChecksumBlock.FixedArenaMap.process_arena_map_refused \
    --show ZipGraceChecksumBlock.FixedArenaFlow.routes_local_arena \
    --show ZipGraceChecksumBlock.FixedArenaFlow.empty_local_arena_requests_page \
    --show ZipGraceChecksumBlock.FixedArenaMapReturn.reply_keeps_used \
    --show ZipGraceChecksumBlock.FixedArenaMapReturn.successful_arena_map_returns \
    --show ZipGraceChecksumBlock.FixedArenaMapCaller.retains_arena_mapping \
    --show ZipGraceChecksumBlock.FixedArenaId.claims_first_arena_id \
    --show ZipGraceChecksumBlock.FixedArenaGlobals.initial_arena_globals \
    --show ZipGraceChecksumBlock.FixedArenaProcessMap.process_maps_and_selects_arena \
    --show ZipGraceChecksumBlock.FixedArenaFirstProcess.process_maps_first_arena_and_claims_id \
    --show ZipGraceChecksumBlock.FixedCacheSlot.reads_fixed_cache_bin \
    --show ZipGraceChecksumBlock.FixedArenaArrays.zeroes_arena_array \
    --show ZipGraceChecksumBlock.FixedArenaCopies.copies_arena_array \
    --show ZipGraceChecksumBlock.FixedArenaRecentRoom.initializes_recent_room \
    --show ZipGraceChecksumBlock.FixedArenaInline.packs_inline_lending_fields \
    --show ZipGraceChecksumBlock.FixedArenaScratch.initializes_arena_scratch \
    --show ZipGraceChecksumBlock.FixedArenaScalars.sets_arena_id \
    --show ZipGraceChecksumBlock.FixedArenaScalars.sets_arena_run_words \
    --show ZipGraceChecksumBlock.FixedArenaScalars.copies_lending_tail \
    --show ZipGraceChecksumBlock.FixedArenaPacked.packs_native_arena \
    --show ZipGraceChecksumBlock.FixedArenaHeapCopy.installs_native_arena \
    --show ZipGraceChecksumBlock.FixedArenaReturn.returns_from_local_arena \
    --show ZipGraceChecksumBlock.FixedArenaBody.builds_and_returns_native_arena \
    --show ZipGraceChecksumBlock.FixedArenaFirstProcess.process_creates_first_local_arena \
    --show ZipGraceChecksumBlock.FixedArenaPlacement.page_is_writable \
    --show ZipGraceChecksumBlock.FixedArenaPlacement.fresh_mapping_avoids_text \
    --show ZipGraceChecksumBlock.FixedArenaPlacement.fresh_mapping_avoids_stack \
    --show ZipGraceChecksumBlock.FixedFallbackClass.chooses_fallback_bin \
    --show ZipGraceChecksumBlock.FixedArenaPlacement.fresh_mapping_avoids_used \
    --show ZipGraceChecksumBlock.FixedFallbackMiss.calls_table_bin_allocator \
    --show ZipGraceChecksumBlock.FixedFallbackFlow.process_first_arena_dispatches_page \
    --show ZipGraceChecksumBlock.FixedPageEntry.enters_large_page_allocator \
    --show ZipGraceChecksumBlock.FixedEmptyDrain.drains_empty_delayed_list \
    --show ZipGraceChecksumBlock.FixedPageDrainCall.empty_page_calls_drain \
    --show ZipGraceChecksumBlock.FixedPageDrainFlow.drains_then_checks_empty_bin \
    --show ZipGraceChecksumBlock.FixedEmptyPageSearch.searches_empty_page_bin \
    --show ZipGraceChecksumBlock.FixedPageBinMiss.returns_page_miss \
    --show ZipGraceChecksumBlock.FixedPageEntryMiss.allocator_enters_and_misses \
    --show ZipGraceChecksumBlock.FixedPageSweepCall.calls_sweep_after_page_miss \
    --show ZipGraceChecksumBlock.FixedPageToSweep.allocator_calls_sweep \
    --show ZipGraceChecksumBlock.FixedSweepLoop.scans_empty_bins \
    --show ZipGraceChecksumBlock.FixedSweep.sweeps_empty_arena \
    --show ZipGraceChecksumBlock.FixedGain.first_gain \
    --show ZipGraceChecksumBlock.FixedPageSweepFlow.allocator_sweeps_first_arena \
    --show ZipGraceChecksumBlock.FixedPageRefillCall.calls_first_page_constructor \
    --show ZipGraceChecksumBlock.FixedMediumRoute.calls_medium \
    --show ZipGraceChecksumBlock.FixedMediumMapCall.calls_medium_segment_mapper \
    --show ZipGraceChecksumBlock.FixedSegmentMapCall.calls_segment_mmap \
    --show ZipGraceChecksumBlock.FixedMediumMmap.reaches_medium_mmap \
    --show ZipGraceChecksumBlock.FixedMediumMmap.process_medium_map_success \
    --show ZipGraceChecksumBlock.FixedMediumMmap.process_medium_map_refused \
    --show ZipGraceChecksumBlock.FixedMediumMmapFlow.medium_mapping_request \
    --show ZipGraceChecksumBlock.FixedFirstMediumMmap.first_page_reaches_mmap \
    --show ZipGraceChecksumBlock.FixedMapReturnShared.returns_nonnegative_mapping \
    --show ZipGraceChecksumBlock.FixedMediumMapReturn.successful_medium_map_returns \
    --show ZipGraceChecksumBlock.FixedFirstMediumReply.process_first_page_mapping_returns \
    --show ZipGraceChecksumBlock.FixedMediumRetry.tests_medium_alignment \
    --show ZipGraceChecksumBlock.FixedMediumRetry.calls_medium_unmap \
    --show ZipGraceChecksumBlock.FixedMediumRetry.keeps_aligned_medium_mapping \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetry.process_first_unaligned_mapping \
    --show ZipGraceChecksumBlock.FixedMediumMmap.reaches_map_trap \
    --show ZipGraceChecksumBlock.KeepUnmapStub.process_unmaps_preserving_retry_registers \
    --show ZipGraceChecksumBlock.FixedMediumRetryCall.retries_medium_mmap \
    --show ZipGraceChecksumBlock.FixedMediumRetryProcess.process_discards_and_retries_medium \
    --show ZipGraceChecksumBlock.FixedMediumRetryProcess.retry_extent_for_grace \
    --show ZipGraceChecksumBlock.FixedMediumRetryProcess.retry_map_success \
    --show ZipGraceChecksumBlock.FixedMediumRetryProcess.retry_map_refused \
    --show ZipGraceChecksumBlock.FixedMediumRetryProcess.retry_map_returns \
    --show ZipGraceChecksumBlock.FixedMediumAlignedBase.rounds_aligned_medium_base \
    --show ZipGraceChecksumBlock.FixedMediumMetadata.stores_segment_origin \
    --show ZipGraceChecksumBlock.FixedMediumMetadata.stores_segment_size_and_flag \
    --show ZipGraceChecksumBlock.FixedMediumReturn.returns_positive_segment_to_epilogue \
    --show ZipGraceChecksumBlock.FixedMediumReturn.returns_from_medium_segment \
    --show ZipGraceChecksumBlock.FixedMediumInstall.installs_and_returns_aligned_segment \
    --show ZipGraceChecksumBlock.FixedMapReturnShared.reply_writable \
    --show ZipGraceChecksumBlock.FixedMediumRetryProcess.process_discards_and_retries_with_frame \
    --show ZipGraceChecksumBlock.FixedFirstMediumMmap.first_page_reaches_mmap_with_frame \
    --show ZipGraceChecksumBlock.FixedMediumRetryInstall.installs_aligned_retry_reply \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_medium_mapping_reaches_retry \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_page_returns_after_medium_retry \
    --show ZipGraceChecksumBlock.FixedMediumPageResult.successful_segment_enters_page_setup \
    --show ZipGraceChecksumBlock.FixedMediumPageResult.stores_medium_page_shift \
    --show ZipGraceChecksumBlock.FixedMediumPageResult.stores_medium_page_dimensions \
    --show ZipGraceChecksumBlock.FixedMediumPageResult.clears_medium_page_queue_words \
    --show ZipGraceChecksumBlock.FixedMediumPageResult.enters_first_medium_page_header \
    --show ZipGraceChecksumBlock.FixedMediumPageResult.prepares_first_medium_page_header \
    --show ZipGraceChecksumBlock.FixedFirstMediumMmap.first_page_reaches_mmap_with_caller \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_medium_mapping_reaches_retry_with_stack \
    --show ZipGraceChecksumBlock.FixedMediumRetryInstall.fresh_segment_disjoint_from_frame \
    --show ZipGraceChecksumBlock.FixedMediumRetryInstall.installs_aligned_retry_with_stack \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_page_reaches_headers_after_medium_retry \
    --show ZipGraceChecksumBlock.FixedMediumPageLoop.clears_indexed_page_field \
    --show ZipGraceChecksumBlock.FixedMediumPageLoop.sets_page_new_flag \
    --show ZipGraceChecksumBlock.FixedMediumPageLoop.stores_medium_page_payload \
    --show ZipGraceChecksumBlock.FixedMediumPageLoop.advances_medium_page_index \
    --show ZipGraceChecksumBlock.FixedMediumPageIteration.initializes_one_medium_page_header \
    --show ZipGraceChecksumBlock.FixedMediumPageIteration.initializes_all_medium_page_headers \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_page_reaches_headers_with_permissions \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_page_initializes_medium_headers_after_retry \
    --show ZipGraceChecksumBlock.FixedMediumEpilogue.returns_through_medium_epilogue \
    --show ZipGraceChecksumBlock.FixedMediumEpilogue.transfer_saved_medium_cells \
    --show ZipGraceChecksumBlock.FixedMediumPageReturn.returns_from_medium_page \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_page_returns_initialized_medium_segment \
    --show ZipGraceChecksumBlock.FixedMediumPageIteration.initialized_first_page_is_free \
    --show ZipGraceChecksumBlock.FixedMediumAttachCall.calls_medium_segment_attach \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_page_returns_segment_ready_for_attach \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_page_calls_attach_after_retry \
    --show ZipGraceChecksumBlock.FixedMediumFreePage.selects_first_free_medium_page \
    --show ZipGraceChecksumBlock.FixedMediumActivatePage.marks_first_medium_page_in_use_and_held \
    --show ZipGraceChecksumBlock.FixedMediumActivatePage.records_first_used_medium_page \
    --show ZipGraceChecksumBlock.FixedMediumTakeBlank.takes_first_blank_medium_page \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_page_enters_attach_with_frame \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_page_takes_blank_after_retry \
    --show ZipGraceChecksumBlock.FixedMediumPageIteration.initialized_first_page_payload \
    --show ZipGraceChecksumBlock.FixedMediumPageCapacity.masks_page_pointer_to_segment \
    --show ZipGraceChecksumBlock.FixedMediumPageCapacity.copies_masked_segment_base \
    --show ZipGraceChecksumBlock.FixedMediumPageCapacity.loads_medium_page_shift \
    --show ZipGraceChecksumBlock.FixedMediumPageCapacity.spills_first_medium_page_stride \
    --show ZipGraceChecksumBlock.FixedMediumPageCapacity.medium_page_class_87_capacity \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_page_spills_page_stride_after_retry \
    --show ZipGraceChecksumBlock.FixedMediumPageCapacity.computes_first_medium_page_offset \
    --show ZipGraceChecksumBlock.FixedMediumPageCapacity.computes_first_medium_page_length \
    --show ZipGraceChecksumBlock.FixedMediumPageCapacity.computes_first_medium_page_bytes \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_page_computes_usable_bytes_after_retry \
    --show ZipGraceChecksumBlock.FixedMediumPageReset.clears_initial_page_field \
    --show ZipGraceChecksumBlock.FixedMediumPageReset.clears_initial_page_words \
    --show ZipGraceChecksumBlock.FixedMediumPageReserve.stores_medium_block_size \
    --show ZipGraceChecksumBlock.FixedMediumPageReserve.stores_medium_reserved_blocks \
    --show ZipGraceChecksumBlock.FixedMediumPageReserve.stores_medium_page_bin \
    --show ZipGraceChecksumBlock.FixedMediumPageReserve.initializes_first_medium_page \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_page_initializes_block_fields_after_retry \
    --show ZipGraceChecksumBlock.FixedMediumOwnerStore.stores_medium_segment_owner \
    --show ZipGraceChecksumBlock.FixedMediumOwnerStore.prepares_medium_segment_owner \
    --show ZipGraceChecksumBlock.FixedMediumOwnerStore.attaches_medium_segment_owner \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_page_stores_segment_owner_after_retry \
    --show ZipGraceChecksumBlock.FixedMediumQueueChoice.first_medium_segment_is_unfilled \
    --show ZipGraceChecksumBlock.FixedMediumQueueChoice.increments_medium_unfilled_count \
    --show ZipGraceChecksumBlock.FixedMediumQueueChoice.loads_empty_medium_queue_head \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_page_selects_unfilled_queue_after_retry \
    --show ZipGraceChecksumBlock.FixedMediumQueueChoice.clears_medium_queue_backlink \
    --show ZipGraceChecksumBlock.FixedMediumQueueChoice.clears_medium_queue_forward_link \
    --show ZipGraceChecksumBlock.FixedMediumQueueChoice.installs_medium_queue_head \
    --show ZipGraceChecksumBlock.FixedMediumQueueChoice.inserts_into_empty_medium_segment_queue \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_page_inserts_segment_into_empty_queue \
    --show ZipGraceChecksumBlock.FixedMediumOwnerStore.stores_medium_owner_at \
    --show ZipGraceChecksumBlock.FixedMediumOwnerStore.prepares_medium_page_owner \
    --show ZipGraceChecksumBlock.FixedMediumOwnerStore.activates_attached_medium_page_owner \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_page_activates_attached_page_after_retry \
    --show ZipGraceChecksumBlock.FixedMediumQueueChoice.loads_empty_medium_bin_head \
    --show ZipGraceChecksumBlock.FixedMediumQueueChoice.clears_medium_bin_forward_link \
    --show ZipGraceChecksumBlock.FixedMediumQueueChoice.inserts_into_empty_medium_page_bin \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_page_enters_empty_class_bin_after_retry \
    --show ZipGraceChecksumBlock.FixedMediumAttachReturn.transfer_saved_attach \
    --show ZipGraceChecksumBlock.FixedMediumAttachReturn.returns_initialized_medium_page \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_page_returns_attached_page_after_retry \
    --show ZipGraceChecksumBlock.FixedMediumAttachReturn.returns_from_medium_page_attachment \
    --show ZipGraceChecksumBlock.FixedMediumConstructorReturn.returns_first_constructed_page \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_page_returns_to_refill_after_retry \
    --show ZipGraceChecksumBlock.FixedMediumFreePage.FirstPageSelected.saved_fp \
    --show ZipGraceChecksumBlock.FixedMediumTakeBlank.BlankPageTaken.saved_fp \
    --show ZipGraceChecksumBlock.FixedMediumBlockRefill.accepts_first_constructed_page \
    --show ZipGraceChecksumBlock.FixedMediumBlockRefill.empty_page_needs_first_block \
    --show ZipGraceChecksumBlock.FixedMediumBlockRefill.loads_blank_block_geometry \
    --show ZipGraceChecksumBlock.FixedMediumBlockRefill.computes_payload_offset_in_4k \
    --show ZipGraceChecksumBlock.FixedMediumBlockRefill.computes_one_block_for_first_refill \
    --show ZipGraceChecksumBlock.FixedMediumBlockRefill.picks_one_block_on_first_refill \
    --show ZipGraceChecksumBlock.FixedMediumBlockRefill.admits_the_first_block_within_reserved_capacity \
    --show ZipGraceChecksumBlock.FixedMediumBlockRefill.stores_first_refill_word \
    --show ZipGraceChecksumBlock.FixedMediumBlockRefill.prepares_first_block_link \
    --show ZipGraceChecksumBlock.FixedMediumBlockRefill.prepares_first_free_head_install \
    --show ZipGraceChecksumBlock.FixedMediumBlockRefill.ends_first_block_extension \
    --show ZipGraceChecksumBlock.FixedMediumBlockRefill.initializes_first_free_block \
    --show ZipGraceChecksumBlock.FixedMediumBlockRefill.saves_nonnull_first_free_block \
    --show ZipGraceChecksumBlock.FixedMediumBlockRefill.loads_first_block_next_pointer \
    --show ZipGraceChecksumBlock.FixedMediumBlockRefill.prepares_first_used_increment \
    --show ZipGraceChecksumBlock.FixedMediumBlockRefill.puts_first_block_in_return_register \
    --show ZipGraceChecksumBlock.FixedMediumBlockRefill.pops_first_free_block \
    --show ZipGraceChecksumBlock.FixedMediumBlockRefill.allocates_first_block_from_constructed_page \
    --show ZipGraceChecksumBlock.FixedMediumBlockRefill.initialized_first_block_word \
    --show ZipGraceChecksumBlock.FixedMediumBlockRefill.preserve_initial_block_words \
    --show ZipGraceChecksumBlock.FixedMediumRetryInstall.fresh_segment_disjoint_from_frame \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_page_supplies_first_allocator_block \
    --show ZipGraceChecksumBlock.FixedPageEntry.page_saved_registers \
    --show ZipGraceChecksumBlock.FixedFirstAllocatorFlow.enters_first_constructor_from_allocator \
    --show ZipGraceChecksumBlock.FixedFirstMediumRetryFlow.first_page_returns_allocated_block_to_fallback_caller \
    --show ZipGraceChecksumBlock.FixedFirstAllocatorFlow.large_allocator_returns_first_block_after_retry \
    --show ZipGraceChecksumBlock.FixedFallbackResult.saves_fallback_block_for_return \
    --show ZipGraceChecksumBlock.FixedFallbackFlow.first_arena_and_retry_supply_fallback_block \
    --show ZipGraceChecksumBlock.FixedFallbackTls.installs_new_arena_in_tls \
    --show ZipGraceChecksumBlock.FixedFallbackTls.enters_first_tls_destructor_install \
    --show ZipGraceChecksumBlock.FixedFallbackTls.stages_first_tls_flag \
    --show ZipGraceChecksumBlock.FixedFallbackTls.stores_first_tls_flag \
    --show ZipGraceChecksumBlock.FixedFallbackTls.enables_tls_and_selects_empty_list \
    --show ZipGraceChecksumBlock.FixedFallbackTls.installs_first_destructor_node \
    --show ZipGraceChecksumBlock.FixedFallbackTls.returns_first_fallback_block \
    --show ZipGraceChecksumBlock.FixedFallbackTls.first_fallback_result_registers_destructor_and_returns \
    --show ZipGraceChecksumBlock.FixedStartupTls.load_and_install_main_tls \
    --show ZipGraceChecksumBlock.FixedFallbackFlow.preserves_initial_startup_tls \
    --show ZipGraceChecksumBlock.FixedFallbackFlow.continues_fallback_after_saved_block \
    --show ZipGraceChecksumBlock.FixedFallbackFlow.first_arena_and_retry_return_through_fallback \
    --show ZipGraceChecksumBlock.FixedFallbackFlow.first_fallback_returns_allocated_block \
    --show ZipGraceChecksumBlock.FixedTableAllocationReturn.saves_table_allocator_result \
    --show ZipGraceChecksumBlock.FixedTableAllocationReturn.selects_nonnull_table_block \
    --show ZipGraceChecksumBlock.FixedTableAllocationReturn.copies_allocated_table_pair \
    --show ZipGraceChecksumBlock.FixedTableAllocationReturn.copies_tables_after_first_fallback \
    --show ZipGraceChecksumBlock.FixedTableAllocationReturn.first_fallback_trace_copies_table_bytes \
    --show ZipGraceChecksumBlock.FixedTableEpilogue.returns_table_block_to_decoder \
    --show ZipGraceChecksumBlock.FixedTableEpilogue.table_slots_from_constructor \
    --show ZipGraceChecksumBlock.FixedTableEpilogue.finishes_copy_and_returns_original_table_bytes \
    --show ZipGraceChecksumBlock.FixedTableEpilogue.first_fallback_trace_returns_heap_tables \
    --show ZipGraceChecksumBlock.FixedTableEpilogue.first_fallback_entry_to_decoder_with_heap_tables \
    --show ZipGraceChecksumBlock.FixedTableMissFlow.table_pair_calls_first_fallback \
    --show ZipGraceChecksumBlock.FixedTableMissFlow.table_pair_returns_mir_tables_after_first_retry \
    --show ZipGraceChecksumBlock.FixedTablePair.fixed_branch_builds_tables_with_frame \
    --show ZipGraceChecksumBlock.FixedStartupTls.load_and_install_main_tls_with_empty_arena_cache \
    --show ZipGraceChecksumBlock.FixedTableMissFlow.fixed_branch_returns_mir_heap_tables \
    --show ZipGraceChecksumBlock.FixedTableSetEntry.fixed_decoder_calls_table_set \
    --show ZipGraceChecksumBlock.FixedCodeLengths.loaded_fixed_literal_length \
    --show ZipGraceChecksumBlock.FixedCodeLengths.loaded_fixed_distance_length \
    --show ZipGraceChecksumBlock.FixedCodeSetCall.tables_set_calls_literal_code_set \
    --show ZipGraceChecksumBlock.FixedCodeSetInput.fixed_decoder_enters_code_set \
    --show ZipGraceChecksumBlock.FixedCodeLengthCopyCall.code_set_calls_length_copy \
    --show ZipGraceChecksumBlock.FixedCodeLengthCopyCall.code_set_copies_lengths \
    --show ZipGraceChecksumBlock.FixedCodeLengthCopyCall.code_set_copies_linked_fixed_lengths \
    --show ZipGraceChecksumBlock.FixedCodeSymbolCount.stores_code_symbol_count \
    --show ZipGraceChecksumBlock.FixedCodedScratch.initializes_coded_array_and_loop_counters \
    --show ZipGraceChecksumBlock.FixedCodeLengthCopyCall.code_set_calls_slice_copy \
    --show ZipGraceChecksumBlock.FixedCodeLengthCopyCall.code_set_copies_slice \
    --show ZipGraceChecksumBlock.DynamicCodeSetListingInput.copies_dynamic_code_lengths \
    --show ZipGraceChecksumBlock.DynamicCodeSetListingInput.prepares_dynamic_code_listing \
    --show ZipGraceChecksumBlock.DynamicCodeListingCount.advances_listing_after_length_load \
    --show ZipGraceChecksumBlock.DynamicCodeListingWriteLoad.writes_dynamic_listing_symbol \
    --show ZipGraceChecksumBlock.DynamicCodeListingWriteLoad.loads_dynamic_listing_length \
    --show ZipGraceChecksumBlock.DynamicCodeListingStep.advances_dynamic_code_listing \
    --show ZipGraceChecksumBlock.DynamicCodeListingStep.takes_first_dynamic_listing_step \
    --show ZipGraceChecksumBlock.DynamicCodeListingRank.find_listed_symbol \
    --show ZipGraceChecksumBlock.DynamicCodeListingLoop.extends_dynamic_symbol_list \
    --show ZipGraceChecksumBlock.DynamicCodeListingLoop.lists_dynamic_symbols_up_to \
    --show ZipGraceChecksumBlock.FixedCodeListIteration.leaves_code_symbol_listing \
    --show ZipGraceChecksumBlock.DynamicCodeHistogramStart.reaches_dynamic_histogram_start \
    --show ZipGraceChecksumBlock.DynamicCodeHistogramStart.starts_dynamic_histogram_after_listing \
    --show ZipGraceChecksumBlock.DynamicCodeHistogramStart.dynamic_code_set_reaches_histogram_start \
    --show ZipGraceChecksumBlock.DynamicHistogramGuard.tests_dynamic_histogram_guard \
    --show ZipGraceChecksumBlock.DynamicHistogramRead.reads_dynamic_histogram_length \
    --show ZipGraceChecksumBlock.DynamicHistogramIncrement.increments_dynamic_bucket \
    --show ZipGraceChecksumBlock.DynamicHistogramLoop.counts_dynamic_histogram_prefix \
    --show ZipGraceChecksumBlock.DynamicHistogramLoop.finishes_dynamic_histogram \
    --show ZipGraceChecksumBlock.DynamicHistogramCounts.dynamic_bins_match_bl_count \
    --show ZipGraceChecksumBlock.DynamicHistogramCounts.dynamic_unlisted_are_zero_lengths \
    --show ZipGraceChecksumBlock.DynamicHistogramCounts.dynamic_code_set_finishes_histogram \
    --show ZipGraceChecksumBlock.FixedCodeSumInit.enters_code_sum \
    --show ZipGraceChecksumBlock.DynamicCanonicalSeed.seeds_dynamic_canonical_counts \
    --show ZipGraceChecksumBlock.FixedCodeSumRead.loads_histogram_bin_for_sum \
    --show ZipGraceChecksumBlock.DynamicCodeSumArithmetic.updates_cumulative_locals \
    --show ZipGraceChecksumBlock.DynamicCodeSumIteration.accumulates_one_code_length \
    --show ZipGraceChecksumBlock.DynamicCumulativePrefix.extends_dynamic_cumulative_prefix \
    --show ZipGraceChecksumBlock.DynamicCumulativePrefix.counts_dynamic_cumulative_prefix \
    --show ZipGraceChecksumBlock.DynamicCumulativeRun.finishes_dynamic_cumulative_scan \
    --show ZipGraceChecksumBlock.FixedCodeSumExit.stores_last_range \
    --show ZipGraceChecksumBlock.DynamicSortSpaceGuard.tests_dynamic_code_space \
    --show ZipGraceChecksumBlock.DynamicSortBoundary.prepares_dynamic_sort_boundary \
    --show ZipGraceChecksumBlock.DynamicSortGuard.tests_dynamic_sort_guard \
    --show ZipGraceChecksumBlock.DynamicSortRead.reads_dynamic_sort_symbol \
    --show ZipGraceChecksumBlock.FixedCodeSortPosition.loads_sort_position \
    --show ZipGraceChecksumBlock.DynamicSortPrefix.writes_dynamic_sort_symbol \
    --show ZipGraceChecksumBlock.DynamicSortScaled.computes_dynamic_scaled_code \
    --show ZipGraceChecksumBlock.DynamicSortReverse.reverses_dynamic_scaled_word \
    --show ZipGraceChecksumBlock.DynamicSortMath.dynamic_sort_values \
    --show ZipGraceChecksumBlock.FixedCodeSortAdvance.advances_sort_cursor \
    --show ZipGraceChecksumBlock.DynamicSortIteration.sorts_one_dynamic_symbol \
    --show ZipGraceChecksumBlock.DynamicSortLoop.extends_dynamic_sort_nonzero \
    --show ZipGraceChecksumBlock.DynamicSortLoop.sorts_dynamic_prefix \
    --show ZipGraceChecksumBlock.DynamicSortLoop.finishes_dynamic_sort \
    --show ZipGraceChecksumBlock.DynamicSortLoop.canonical_sort_from_dynamic_boundary \
    --show ZipGraceChecksumBlock.DynamicCodeReturn.jumps_to_code_epilogue \
    --show ZipGraceChecksumBlock.DynamicCodeReturn.dynamic_boundary_reaches_code_epilogue \
    --show ZipGraceChecksumBlock.DynamicCodeReturn.returns_dynamic_code_from_boundary \
    --show ZipGraceChecksumBlock.DynamicCodeReturn.returns_dynamic_code_after_cumulative_scan \
    --show ZipGraceChecksumBlock.DynamicWholeField.loads_dynamic_hclen_used \
    --show ZipGraceChecksumBlock.DynamicWholeBranch.checks_dynamic_hclen_whole \
    --show ZipGraceChecksumBlock.DynamicRunFillCall.calls_dynamic_run_table_fill \
    --show ZipGraceChecksumBlock.DynamicHclenCaller.dispatches_dynamic_hclen_after_code_return \
    --show ZipGraceChecksumBlock.DynamicHclenCaller.dynamic_code_return_reaches_fill_or_header_failure \
    --show ZipGraceChecksumBlock.FixedCodedScratch.code_set_prepares_fixed_symbol_listing \
    --show ZipGraceChecksumBlock.FixedCodeListIteration.lists_one_fixed_symbol \
    --show ZipGraceChecksumBlock.FixedCodeListing.extends_fixed_symbol_list \
    --show ZipGraceChecksumBlock.FixedCodeListing.finishes_listing_all_fixed_symbols \
    --show ZipGraceChecksumBlock.NativeLoopCert.verified_relative_move \
    --show ZipGraceChecksumBlock.FixedCodeHistogramInit.starts_fixed_length_histogram \
    --show ZipGraceChecksumBlock.FixedHistogramIteration.counts_one_fixed_symbol \
    --show ZipGraceChecksumBlock.FixedCodeHistogram.fixed_histogram_bin \
    --show ZipGraceChecksumBlock.FixedCodeHistogram.finishes_fixed_length_histogram \
    --show ZipGraceChecksumBlock.FixedCodeCumulative.all_fixed_symbols \
    --show ZipGraceChecksumBlock.FixedCodeCumulative.fixed_code_space_filled \
    --show ZipGraceChecksumBlock.FixedCodeSumInit.starts_cumulative_code_counts \
    --show ZipGraceChecksumBlock.FixedCodeSumLocal.updates_fixed_sum_locals \
    --show ZipGraceChecksumBlock.FixedCodeSumIteration.accumulates_one_fixed_code_length \
    --show ZipGraceChecksumBlock.FixedCodeSumLoop.cumulative_counts_up_to \
    --show ZipGraceChecksumBlock.FixedCodeSumExit.finishes_fixed_cumulative_loop \
    --show ZipGraceChecksumBlock.FixedCodeSortingInput.prepares_fixed_code_sorting \
    --show ZipGraceChecksumBlock.FixedCodeLengths.linked_reverse_byte \
    --show ZipGraceChecksumBlock.FixedCodeLengths.loaded_reverse_byte \
    --show ZipGraceChecksumBlock.FixedCodeSortMath.positions_distinct \
    --show ZipGraceChecksumBlock.FixedCodeSortPrefix.writes_fixed_sort_symbol \
    --show ZipGraceChecksumBlock.FixedCodeSortWire.computes_fixed_wire_word \
    --show ZipGraceChecksumBlock.FixedCodeSortIteration.sorts_one_fixed_symbol \
    --show ZipGraceChecksumBlock.FixedCodeReverseTable.launch_has_reverse_table \
    --show ZipGraceChecksumBlock.FixedCodeSortLoop.fixed_sorting_up_to \
    --show ZipGraceChecksumBlock.FixedCodeSortExit.finishes_fixed_sorting \
    --show ZipGraceChecksumBlock.FixedCodeMeasuredSorted.measures_and_sorts_fixed_code \
    --show ZipGraceChecksumBlock.FixedCodeLengthCopyCall.transfer_code_saved_slots \
    --show ZipGraceChecksumBlock.FixedCodeMetadata.preserves_code_metadata \
    --show ZipGraceChecksumBlock.FixedCodeEntry.fixed_code_set_builds_tables \
    --show ZipGraceChecksumBlock.FixedCodeFramePreserved.fixed_frame_slots \
    --show ZipGraceChecksumBlock.FixedCodeEndToEnd.fixed_code_set_returns \
    --show ZipGraceChecksumBlock.FixedCodePairCalls.computes_fixed_pair_codes \
    --show ZipGraceChecksumBlock.FixedTableFillGuards.passes_fixed_table_guards \
    --show ZipGraceChecksumBlock.FixedCodePairGuards.reaches_fixed_table_fill_setup \
    --show ZipGraceChecksumBlock.FixedCodeSpecMath.spec_code \
    --show ZipGraceChecksumBlock.FixedCodeSpecMath.spec_listed_symbol \
    --show ZipGraceChecksumBlock.FixedDecoderBeforeFill.fixed_decoder_reaches_fill_setup \
    --show ZipGraceChecksumBlock.FixedTableFirstFillCall.calls_fixed_distance_fill \
    --show ZipGraceChecksumBlock.FixedTableFillFrame.enters_fixed_fill_frame \
    --show ZipGraceChecksumBlock.FixedTableFillEntry.prepares_fixed_table_fill \
    --show ZipGraceChecksumBlock.FixedFillWidenCall.calls_fixed_fill_widen_copy \
    --show ZipGraceChecksumBlock.FixedFillWiden.widens_fixed_root \
    --show ZipGraceChecksumBlock.FixedFillLimitRead.loads_fixed_fill_limit \
    --show ZipGraceChecksumBlock.FixedFillSymbolGate.tests_fixed_fill_symbol_gate \
    --show GraceZipReturnSlotSyscalls.ActiveFrame.activate \
    --show GraceZipReturnSlotSyscalls.ActiveFrame.span \
    --show GraceZipReturnSlotSyscalls.ActiveFrame.discharge \
    --show GraceZipReturnSlotSyscalls.FixedRestores.fixed_slot \
    --show GraceZipReturnSlotSyscalls.RestoreSuffix.suffix \
    --show ZipGraceChecksumBlock.FixedTableFillLoopEntry.enters_fixed_root_loop \
    --show ZipGraceChecksumBlock.FixedTableFillCodeReads.reads_fixed_fill_code_field \
    --show ZipGraceChecksumBlock.FixedTableFillCodeReads.buffers_fixed_sorted_symbol \
    --show ZipGraceChecksumBlock.FixedFillExtras.launch_has_fixed_extras \
    --show ZipGraceChecksumBlock.FixedFillExtraExec.loads_fixed_extra_bits \
    --show ZipGraceChecksumBlock.FixedTableFillPack.packs_fixed_fill_entry \
    --show ZipGraceChecksumBlock.FixedFillRootStore.stores_fixed_root_entry \
    --show ZipGraceChecksumBlock.FixedFillCodeLayout.fixed_fill_symbol \
    --show ZipGraceChecksumBlock.FixedFillCodeLayout.keeps_fill_code \
    --show ZipGraceChecksumBlock.FixedFillSymbolStep.writes_one_fixed_fill_symbol \
    --show GraceZipReturnSlotSyscalls.TableGuard.table_guard \
    --show ZipGraceChecksumBlock.FixedFillSymbolRun.fills_fixed_symbol_range \
    --show ZipGraceChecksumBlock.FixedFillShort.fills_fixed_short_levels \
    --show ZipGraceChecksumBlock.FixedTableFillLongTail.finishes_fixed_empty_long_tail \
    --show ZipGraceChecksumBlock.FixedTableFillEpilogue.returns_from_fixed_table_fill \
    --show ZipGraceChecksumBlock.FixedFillEndToEnd.fills_and_returns_fixed_table \
    --show ZipGraceChecksumBlock.FixedFillRootSpec.fixed_root_resolves_word \
    --show ZipGraceChecksumBlock.FixedFillRootSpec.fixed_root_not_sentinel \
    --show ZipGraceChecksumBlock.FixedFillRootSpec.fixed_root_symbol_unique \
    --show ZipGraceChecksumBlock.TableGuardBridge.table_restore \
    --show ZipGraceChecksumBlock.FixedDecoderBeforeFill.fixed_decoder_reaches_fill_setup_with_frame \
    --show ZipGraceChecksumBlock.FixedTableSecondFillCall.calls_fixed_literal_fill \
    --show ZipGraceChecksumBlock.FixedTablesSetReturn.returns_true_after_fixed_fills \
    --show ZipGraceChecksumBlock.FixedFillPair.fills_fixed_pair_and_returns \
    --show ZipGraceChecksumBlock.FixedDecoderTablesReady.decoder_builds_fixed_tables \
    --show ZipGraceChecksumBlock.FixedDecoderTablesReady.lookup_fixed_native_root \
    --show ZipGraceChecksumBlock.FixedDecoderCacheHandoff.installs_fixed_table_in_empty_cache \
    --show ZipGraceChecksumBlock.FixedDecoderSymbolsCall.calls_fixed_symbols \
    --show ZipGraceChecksumBlock.FixedDecoderFirstCall.decoder_enters_first_fixed_symbols \
    --show ZipGraceChecksumBlock.FixedSymbolsRefillEntry.prepares_first_symbols_refill \
    --show ZipGraceChecksumBlock.FixedDecoderIntoRefill.decoder_prepares_first_fixed_refill \
    --show ZipGraceChecksumBlock.FixedDecoderLookupLoad.loads_fixed_decoder_root \
    --show ZipGraceChecksumBlock.FixedDecoderLookupSelect.selects_fixed_root_hit \
    --show ZipGraceChecksumBlock.FixedDecoderFirstLookup.decoder_takes_direct_fixed_root \
    --show ZipGraceChecksumBlock.FixedSymbolsRefillGuard.selects_slow_symbols_refill \
    --show ZipGraceChecksumBlock.FixedSymbolsWideRefill.refills_symbols_wide \
    --show ZipGraceChecksumBlock.FixedSymbolsShortCall.calls_symbols_short_refill \
    --show ZipGraceChecksumBlock.FixedSymbolsShortCall.joins_symbols_short_refill \
    --show ZipGraceChecksumBlock.FixedDecoderWideHit.decoder_refills_wide_and_matches_first_fixed_symbol \
    --show ZipGraceChecksumBlock.FixedSymbolsCountGuard.tests_fixed_root_count \
    --show ZipGraceChecksumBlock.FixedSymbolsConsume.consumes_fixed_root_bits \
    --show ZipGraceChecksumBlock.FixedDecoderWideConsume.decoder_consumes_first_wide_fixed_symbol \
    --show ZipGraceChecksumBlock.FixedDecoderWideConsume.process_consumes_first_wide_fixed_symbol \
    --show ZipGraceSymbolsMirCheck.FixedSymbolsMirEval.reads_literal_root_slot \
    --show ZipGraceSymbolsMirCheck.FixedSymbolsMirEval.reads_packed_entry \
    --show ZipGraceSymbolsMirCheck.FixedSymbolsMirEval.selects_direct_entry \
    --show ZipGraceSymbolsMirCheck.FixedSymbolsMirEval.admits_available_bits \
    --show ZipGraceSymbolsMirCheck.FixedSymbolsMirEval.consumes_seven_bits \
    --show ZipGraceSymbolsMirCheck.FixedSymbolsMirEval.computes_root_index \
    --show ZipGraceSymbolsMirCheck.FixedSymbolsMirEval.count_guard_values \
    --show ZipGraceSymbolsMirCheck.FixedSymbolsMirEval.consumes_word_count \
    --show ZipGraceChecksumBlock.StoredRefillContract.preserves_bit_reader_at \
    --show ZipGraceChecksumBlock.FixedDecoderWideStream.fixed_wide_consumption_matches_stream \
    --show ZipGraceChecksumBlock.FixedDecoderWideStream.first_fixed_code_decodes \
    --show ZipGraceChecksumBlock.FixedDecoderWideStream.decoder_consumes_first_symbol_of_stream \
    --show ZipGraceChecksumBlock.FixedSymbolsDispatch.dispatches_fixed_symbol \
    --show ZipGraceChecksumBlock.FixedSymbolsLiteralStore.stores_first_fixed_literal \
    --show ZipGraceChecksumBlock.FixedDecoderFirstLiteral.stream_takes_literal \
    --show ZipGraceChecksumBlock.FixedDecoderFirstLiteral.decoder_stores_first_fixed_literal \
    --show ZipGraceChecksumBlock.FixedSymbolsBases.launch_has_fixed_bases \
    --show ZipGraceChecksumBlock.FixedSymbolsBases.keeps_fixed_bases \
    --show ZipGraceChecksumBlock.FixedSymbolsMatchLength.match_length_field \
    --show ZipGraceChecksumBlock.FixedSymbolsMatchLength.computes_match_length \
    --show ZipGraceChecksumBlock.FixedSymbolsDistanceSymbol.tests_distance_symbol \
    --show ZipGraceChecksumBlock.FixedSymbolsDistanceCount.tests_distance_count \
    --show ZipGraceSymbolsMirCheck.FixedSymbolsMirEval.root_request_at_index \
    --show ZipGraceSymbolsMirCheck.FixedSymbolsMirEval.root_loads_encoded_entry \
    --show ZipGraceSymbolsMirCheck.FixedSymbolsMirEval.root_loads_packed_entry_at \
    --show ZipGraceSymbolsMirCheck.FixedSymbolsMirEval.packed_entry_word \
    --show ZipGraceChecksumBlock.FixedDecoderDistanceLoad.loads_fixed_distance_root \
    --show ZipGraceChecksumBlock.FixedDecoderDistanceSelect.selects_fixed_distance_root_hit \
    --show ZipGraceChecksumBlock.FixedDecoderDistanceLookup.decoder_selects_fixed_distance_root \
    --show ZipGraceChecksumBlock.FixedDecoderFirstMatch.decoder_matches_first_fixed_distance \
    --show ZipGraceChecksumBlock.FixedMatchEntryFields.read_fixed_entry_fields \
    --show ZipGraceChecksumBlock.FixedSymbolsMatchDistance.match_distance_field \
    --show ZipGraceChecksumBlock.FixedSymbolsMatchDistance.fixed_distance_range \
    --show ZipGraceChecksumBlock.FixedSymbolsMatchDistance.computes_fixed_match_distance \
    --show ZipGraceChecksumBlock.FixedDecoderMatchValues.distance_entry_total \
    --show ZipGraceChecksumBlock.FixedDecoderMatchValues.computes_first_fixed_match_values \
    --show ZipGraceChecksumBlock.FixedDecoderFirstMatchProcess.process_computes_first_wide_fixed_match \
    --show ZipGraceChecksumBlock.FixedMatchSpec.length_from_buffer \
    --show ZipGraceChecksumBlock.FixedMatchSpec.distance_from_buffer \
    --show ZipGraceChecksumBlock.FixedMatchSpec.fixed_match_of_buffered \
    --show ZipGraceChecksumBlock.FixedMatchSpec.fixed_decode_one_from_stream \
    --show ZipGraceChecksumBlock.FixedDecoderMatchSpec.first_fixed_match_decodes \
    --show ZipGraceChecksumBlock.FixedSymbolsEndBlock.packages_symbols_end_of_block \
    --show ZipGraceChecksumBlock.FixedSymbolsEndDispatch.dispatches_symbols_end_payload \
    --show ZipGraceChecksumBlock.FixedSymbolsEndDispatch.selects_symbols_end_result \
    --show ZipGraceChecksumBlock.FixedSymbolsEndResult.builds_symbols_end_result \
    --show ZipGraceChecksumBlock.FixedSymbolsEndCopy.copies_symbols_end_result \
    --show ZipGraceChecksumBlock.FixedSymbolsReturn.returns_to_fixed_symbols_caller \
    --show ZipGraceChecksumBlock.FixedSymbolsReturnContext.symbols_refill_return_context \
    --show ZipGraceChecksumBlock.FixedSymbolsReturnContext.keeps_symbols_return_context \
    --show ZipGraceChecksumBlock.FixedSymbolsEndToCaller.returns_symbols_end_to_caller \
    --show ZipGraceChecksumBlock.FixedDecoderFirstEnd.stream_takes_fixed_end \
    --show ZipGraceChecksumBlock.FixedDecoderFirstEnd.returns_first_fixed_end \
    --show ZipGraceChecksumBlock.FixedDecoderFirstEnd.process_returns_first_wide_fixed_end \
    --show ZipGraceChecksumBlock.FixedSymbolsDistanceConsume.consumes_distance_bits \
    --show ZipGraceChecksumBlock.FixedSymbolsMatchOutputGuards.checks_match_history \
    --show ZipGraceChecksumBlock.FixedSymbolsMatchOutputGuards.checks_match_capacity \
    --show ZipGraceChecksumBlock.FixedSymbolsNextMatchRoot.preloads_next_match_root \
    --show ZipGraceChecksumBlock.FixedSymbolsMatchOutput.prepares_fixed_match_output \
    --show ZipGraceChecksumBlock.FixedSymbolsMatchCopyDispatch.dispatches_match_slack \
    --show ZipGraceChecksumBlock.FixedSymbolsMatchCopyDispatch.dispatches_match_bulk \
    --show ZipGraceChecksumBlock.FixedSymbolsRepeatCall.calls_symbols_repeat \
    --show ZipGraceChecksumBlock.FixedSymbolsRepeatResume.resumes_symbols_repeat \
    --show ZipGraceChecksumBlock.FixedSymbolsRepeatLeaf.runs_symbols_repeat_leaf \
    --show ZipGraceChecksumBlock.FixedSymbolsRepeatLeaf.dispatches_and_runs_symbols_repeat \
    --show ZipGraceChecksumBlock.FixedSymbolsAbi.keeps_symbols_input_slots \
    --show ZipGraceChecksumBlock.FixedSymbolsLiteralResume.resumes_symbols_after_literal \
    --show ZipGraceChecksumBlock.FixedSymbolsMatchResume.packages_symbols_after_match \
    --show ZipGraceChecksumBlock.FixedDecoderLiteralContinue.continues_after_first_fixed_literal \
    --show ZipGraceChecksumBlock.FixedDecoderLiteralContinue.reloops_after_first_fixed_literal \
    --show ZipGraceChecksumBlock.FixedDecoderMatchPrepare.fixed_match_length_range \
    --show ZipGraceChecksumBlock.FixedDecoderMatchPrepare.prepares_output_for_first_fixed_match \
    --show ZipGraceChecksumBlock.FixedDecoderMatchRepeat.resumes_first_fixed_repeat \
    --show ZipGraceChecksumBlock.FixedDecoderMatchRepeat.copies_first_fixed_repeat \
    --show ZipGraceChecksumBlock.FixedSymbolsNormalGate.takes_symbols_more \
    --show ZipGraceChecksumBlock.FixedSymbolsSlowReloop.stashes_slow_reloop \
    --show ZipGraceChecksumBlock.FixedSymbolsSlowReloop.installs_slow_reloop \
    --show ZipGraceChecksumBlock.FixedSymbolsSlowReloop.reloads_slow_descriptors \
    --show ZipGraceChecksumBlock.FixedSymbolsNormalReloop.reloops_symbols_more \
    --show ZipGraceChecksumBlock.DynamicHeaderGuard.tests_dynamic_header_guard \
    --show ZipGraceChecksumBlock.DynamicHeaderFields.extracts_dynamic_counts \
    --show ZipGraceChecksumBlock.DynamicHeaderFields.advances_dynamic_header \
    --show ZipGraceChecksumBlock.DynamicHeaderAccepted.accepted_dynamic_header \
    --show ZipGraceChecksumBlock.DynamicHeaderBuffered.buffered_dynamic_counts \
    --show ZipGraceChecksumBlock.DynamicHeaderBuffered.native_reads_dynamic_fields \
    --show ZipGraceChecksumBlock.FixedDecoderWideStream.wide_consumption_matches_stream \
    --show ZipGraceChecksumBlock.FixedSymbolsWideIteration.consumes_wide_symbols_iteration \
    --show ZipGraceChecksumBlock.FixedSymbolsWideDispatch.dispatches_wide_symbols_iteration \
    --show ZipGraceChecksumBlock.FixedSymbolsWideDispatch.returns_wide_symbols_end \
    --show ZipGraceChecksumBlock.FixedSymbolsWideLiteral.reloops_wide_symbols_literal \
    --show ZipGraceChecksumBlock.FixedSymbolsWideStep.process_reloops_wide_literal \
    --show ZipGraceChecksumBlock.FixedSymbolsWideStep.process_returns_wide_iteration_end \
    --show ZipGraceChecksumBlock.FixedSymbolsLoopMemory.fixed_read_window_matches \
    --show ZipGraceChecksumBlock.FixedSymbolsLoopMemory.keeps_fixed_loop_memory \
    --show ZipGraceChecksumBlock.FixedSymbolsLiteralRun.returns_wide_literal_run \
    --show ZipGraceChecksumBlock.DynamicTripleIndexedStore.writes_indexed_code_length \
    --show ZipGraceChecksumBlock.DynamicTripleBackedge.consumes_indexed_code_length \
    --show ZipGraceChecksumBlock.DynamicTripleJoin.checks_triple_count \
    --show ZipGraceChecksumBlock.DynamicTriplesFromJoin.first_hclen_iteration_after_refill \
    --show ZipGraceChecksumBlock.DynamicTriplesLoopGuard.tests_hclen_loop_head \
    --show ZipGraceChecksumBlock.DynamicTriplesIndexedIteration.advances_hclen_iteration \
    --show ZipGraceChecksumBlock.DynamicTriplesInduction.finishes_hclen_loop \
    --show ZipGraceChecksumBlock.DynamicTriplesInitialize.initializes_hclen_loop \
    --show ZipGraceChecksumBlock.DynamicTriplesInitialize.initializes_and_finishes_hclen_loop \
    --show ZipGraceChecksumBlock.DynamicHclenExitCopy.copies_hclen_exit_scratch \
    --show ZipGraceChecksumBlock.DynamicHclenExitCopy.copies_hclen_exit_value \
    --show ZipGraceChecksumBlock.DynamicHclenCodeCall.calls_dynamic_hclen_code_set \
    --show ZipGraceChecksumBlock.DynamicHclenCodeSetInput.completed_hclen_enters_code_set \
    --show ZipGraceChecksumBlock.DynamicHclenCodeSetInput.preserves_code_set_storage \
    --show ZipGraceChecksumBlock.DynamicHclenCodeSetInput.hclen_loop_result_enters_code_set \
    --show ZipGraceChecksumBlock.FixedSymbolsFastInterface.calls_fast_when_eligible \
    --show ZipGraceChecksumBlock.FixedSymbolsFastInterface.dispatches_fast_reply \
    --show ZipGraceChecksumBlock.FixedSymbolsFastMore.reloops_fast_more \
    --show ZipGraceChecksumBlock.FixedSymbolsFastTerminal.stashes_fast_end \
    --show ZipGraceChecksumBlock.FixedSymbolsFastTerminal.stashes_fast_error \
    --show ZipGraceChecksumBlock.FixedSymbolsFastLoopGate.tests_fast_loop_gate \
    --show ZipGraceChecksumBlock.FixedSymbolsErrorPack.packs_symbols_error \
    --show ZipGraceChecksumBlock.FixedSymbolsErrorDispatch.selects_symbols_error_result \
    --show ZipGraceChecksumBlock.FixedSymbolsErrorDispatch.dispatches_symbols_error_payload \
    --show ZipGraceChecksumBlock.FixedSymbolsErrorResult.builds_symbols_error_result \
    --show ZipGraceChecksumBlock.FixedSymbolsErrorResult.error_header_exact \
    --show ZipGraceChecksumBlock.FixedSymbolsErrorCopy.copies_symbols_error_result \
    --show ZipGraceChecksumBlock.FixedSymbolsErrorToCaller.returns_symbols_packed_error_to_caller \
    --show ZipGraceChecksumBlock.FixedSymbolsErrorToCaller.returns_symbols_error_to_caller \
    --show ZipGraceSymbolsMirCheck.FixedSymbolsMirEval.selects_generic_direct_entry \
    --show ZipGraceChecksumBlock.FixedDecoderLiteralBlock.enters_first_fixed_symbol_loop \
    --show ZipGraceChecksumBlock.FixedDecoderLiteralBlock.process_returns_fixed_constructor_literal_block \
    --show ZipGraceChecksumBlock.FixedSymbolsMirNative.native_fixed_entry_bytes \
    --show ZipGraceChecksumBlock.FixedSymbolsMirNative.wide_iteration_matches_captured_mir \
    --show ZipGraceChecksumBlock.DynamicTripleWideWord.same_triple_refill_load_words \
    --show ZipGraceChecksumBlock.DynamicTripleWideRefill.wide_triple_refill \
    --show ZipGraceChecksumBlock.DynamicTripleWideRefill.advances_wide_hclen_iteration \
    --show ZipGraceChecksumBlock.FixedSymbolsFastNoWork.returns_fast_no_work \
    --show ZipGraceChecksumBlock.FixedSymbolsFastNoWork.reloops_after_fast_no_work \
    --show ZipGraceChecksumBlock.FixedTableMissFlow.fixed_branch_returns_mir_heap_tables_with_frame \
    --show ZipGraceChecksumBlock.FixedDecoderHandoff.decoder_after_first_heap_retry \
    --show ZipGraceChecksumBlock.FixedDecoderHandoff.fixed_branch_enters_first_symbol_loop \
    --show ZipGraceChecksumBlock.FixedDecoderSymbolsConsume.consumes_returned_symbols_end \
    --show ZipGraceChecksumBlock.FixedDecoderSymbolsConsume.consumes_returned_symbols_error \
    --show ZipGraceChecksumBlock.DecoderFinalBlockGate.dispatches_decoder_final_bit \
    --show ZipGraceChecksumBlock.FixedDecoderBlockDecision.decides_after_committing_symbols \
    --show ZipGraceChecksumBlock.FixedDecoderBlockDecision.commits_returned_literal_block \
    --show ZipGraceChecksumBlock.FixedSymbolsFastSkip.reloops_symbols_more_after_fast_skip \
    --show ZipGraceChecksumBlock.FixedDecoderHandoff.aligned_retry_above_linked_data \
    --show ZipGraceChecksumBlock.FixedDecoderHandoff.fixed_handoff_commits_literal_block \
    --show ZipGraceChecksumBlock.FixedDecoderLiteralBlock.enters_first_fixed_symbol_loop_with_frame \
    --show ZipGraceChecksumBlock.FixedDecoderLiteralBlock.process_commits_fixed_constructor_literal_block \
    --show ZipGraceChecksumBlock.FixedDecoderBlockDecision.literal_run_reaches_decoder_decision \
    --show ZipGraceChecksumBlock.FixedHeaderDispatch.fixed_header_enters_table_branch \
    --show ZipGraceChecksumBlock.FixedSymbolsWideLiteral.packages_wide_symbols_literal \
    --show ZipGraceChecksumBlock.FixedSymbolsWideLiteral.reloops_wide_literal_after_fast_skip \
    --show ZipGraceChecksumBlock.DecoderCacheCleanupGate.selects_decoder_cache_cleanup \
    --show ZipGraceChecksumBlock.DecoderCacheCleanupGate.follows_empty_cache_skip \
    --show ZipGraceChecksumBlock.DecoderCacheCleanupGate.chooses_fixed_release_when_dynamic_cache_empty \
    --show ZipGraceChecksumBlock.FixedSymbolsFastLiteralIteration.runs_fast_direct_literal \
    --show ZipGraceChecksumBlock.FixedSymbolsFastWorkLiteral.runs_fast_fixed_work_literal \
    --show ZipGraceChecksumBlock.FixedSymbolsFastWorkLiteral.runs_guarded_fast_fixed_literal \
    --show ZipGraceChecksumBlock.AdlerInit.aligned_reader_bytes \
    --show ZipGraceChecksumBlock.AdlerInit.initializes_checksum_after_alignment \
    --show ZipGraceChecksumBlock.AdlerTrailerEntry.computes_output_checksum_from_reader \
    --show ZipGraceChecksumBlock.AdlerTrailerEntry.prepares_reader_trailer \
    --show ZipGraceChecksumBlock.TrailerComplete.validates_output_checksum_from_reader \
    --show ZipGraceChecksumBlock.DecoderVerifiedReturn.returns_verified_output_from_reader \
    --show ZipGraceChecksumBlock.DecoderStdout.process_writes_verified_output \
    --show ZipGraceChecksumBlock.DecoderTrailerPack.packages_checksum_trailer \
    --show ZipGraceChecksumBlock.DecoderTrailerPack.initializes_coded_checksum_from_cleanup \
    --show ZipGraceChecksumBlock.CodedDecoderReturn.process_returns_coded_output_after_cleanup \
    --show ZipGraceChecksumBlock.CodedDecoderReturn.process_requests_coded_stdout \
    --show ZipGraceChecksumBlock.CodedDecoderReturn.prepares_coded_trailer \
    --show ZipGraceChecksumBlock.DecoderDrain.drains_output_from_reader \
    --show ZipGraceChecksumBlock.DecoderExit.exits_after_reader_trailer \
    --show ZipGraceChecksumBlock.CodedDecoderExit.exits_after_coded_cleanup \
    --show ZipGraceChecksumBlock.FixedLiteralOutput.length_of_wide_literals \
    --show ZipGraceChecksumBlock.FixedLiteralOutput.fixed_literal_output_slice \
    --show ZipGraceChecksumBlock.FixedLiteralOutput.writes_fixed_literal_output_after_release \
    --show ZipGraceChecksumBlock.FixedLiteralOutput.exits_fixed_literal_output_after_release \
    --show ZipGraceChecksumBlock.FixedTableReleaseLocal.prepares_fixed_local_release \
    --show ZipGraceChecksumBlock.FixedTableReleasePush.pushes_fixed_table_and_dispatches \
    --show ZipGraceChecksumBlock.BlockHeaderContract.header_reader_is_buffered \
    --show ZipGraceChecksumBlock.FixedHeaderDispatch.header_enters_block_branch \
    --show ZipGraceChecksumBlock.JoinedBlockHeader.process_wide_refill_enters_codec_branch \
    --show ZipGraceChecksumBlock.FixedSymbolsWideFastStep.process_reloops_wide_literal_after_fast_skip \
    --show ZipGraceChecksumBlock.StoredBlockComplete.prepares_dispatched_stored_payload \
    --show ZipGraceChecksumBlock.StoredBlockComplete.copies_prepared_positive_stored_payload \
    --show ZipGraceChecksumBlock.StoredBlockRefinement.dispatched_stored_block_refines_codec \
    --show ZipGraceChecksumBlock.FixedRetireQuiet.returns_after_quiet_fixed_retire \
    --show ZipGraceChecksumBlock.FixedTableReleaseFooter.finishes_pushed_quiet_retire \
    --show ZipGraceChecksumBlock.FixedQuietReleaseJoin.releases_quiet_fixed_table \
    --show ZipGraceChecksumBlock.FixedQuietReleaseJoin.process_releases_quiet_fixed_table \
    --show ZipGraceChecksumBlock.QuietCodedDecoderExit.exits_after_quiet_fixed_release \
    --show ZipGraceChecksumBlock.MixedStoredFixture.copies_mixed_stored_fixture \
    --show ZipGraceChecksumBlock.MixedStoredReleaseFacts.stored_mixed_cache_remains_decided \
    --show ZipGraceChecksumBlock.MixedStoredReleaseFacts.checks_mixed_trailer_word \
    --show ZipGraceChecksumBlock.MixedStoredReleaseFacts.stored_mixed_keeps_valid_trailer \
    --show ZipGraceChecksumBlock.StoredCallerFrames.transports_stored_caller_frames \
    --show ZipGraceChecksumBlock.MixedStoredExit.exits_from_mixed_footer \
    --show ZipGraceChecksumBlock.MixedStoredExit.exits_after_mixed_stored_fixture \
    --show ZipGraceChecksumBlock.MixedStoredAllocatorTransport.stored_tail_keeps_fixed_release_metadata \
    --show ZipGraceChecksumBlock.MixedStoredAllocatorTransport.stored_tail_keeps_retire_stack \
    --show ZipGraceChecksumBlock.MixedExitFrameTransport.transports_mixed_exit_frame \
    --show ZipGraceChecksumBlock.MixedExitFromStored.exits_from_mixed_stored_source \
    --show ZipGraceChecksumBlock.MixedExitFromStored.mixed_exit_result \
    --show ZipGraceChecksumBlock.FixedRetireEpilogue.returns_from_retire_frame_at \
    --show ZipGraceChecksumBlock.FixedRetireQuiet.returns_after_quiet_retire_at \
    --show ZipGraceChecksumBlock.MixedWarmTableGeometry.mixed_warm_second_page_geometry \
    --show ZipGraceChecksumBlock.MixedWarmReleaseSeparation.warm_release_keeps_allocated_output \
    --show ZipGraceChecksumBlock.MixedWarmReleaseSeparation.warm_release_reads_avoid_stored_copy \
    --show ZipGraceChecksumBlock.MixedInputBytes.mixed_launch_input_is_decoder_wire \
    --show ZipGraceChecksumBlock.SmallRetireReturn.finishes_small_release_after_quiet_retire \
    --show ZipGraceChecksumBlock.SmallQuietBinRelease.releases_last_small_bin_block \
    --show ZipGraceChecksumBlock.SmallQuietRelease.returns_from_small_quiet_release \
    --show ZipGraceChecksumBlock.MainDropQuietSmall.quiet_small_main_release \
    --show ZipGraceChecksumBlock.MainDropFinish.finishes_after_stdout_from \
    --show ZipGraceChecksumBlock.DecoderExit.exits_from_reader_trailer \
    --show ZipGraceChecksumBlock.CodedDecoderExit.exits_from_coded_cleanup \
    --show ZipGraceChecksumBlock.QuietCodedDecoderExit.exits_from_quiet_fixed_release \
    --show ZipGraceChecksumBlock.MixedStoredExit.exits_from_mixed_footer_with \
    --show ZipGraceChecksumBlock.MixedColdOutputCall.calls_cold_local_allocator_for_mixed_output \
    --show ZipGraceChecksumBlock.MixedColdArenaFlow.mixed_cold_arena_dispatches_output_page \
    --show ZipGraceChecksumBlock.MixedColdOutputMmap.cold_output_reaches_medium_mmap \
    --show ZipGraceChecksumBlock.MixedWarmTableAllocation.calls_page_allocator_for_empty_warm_table_bin \
    --show ZipGraceChecksumBlock.MixedWarmTableAllocation.saves_warm_table_allocator_return \
    --show ZipGraceChecksumBlock.MixedWarmSelectSegment.selects_mixed_warm_medium_segment \
    --show ZipGraceChecksumBlock.MixedWarmUnlinkPrep.examines_singleton_warm_links \
    --show ZipGraceChecksumBlock.MixedWarmAttachCall.calls_warm_segment_attach \
    --show ZipGraceChecksumBlock.MixedWarmAllocatorAttach.warm_medium_constructor_calls_attach \
    --show ZipGraceChecksumBlock.MixedPageRefillCall.calls_first_page_constructor_for_bin \
    --show ZipGraceChecksumBlock.MixedWarmSecondPageSelect.selects_warm_second_medium_page \
    --show ZipGraceChecksumBlock.MixedWarmSecondPageTake.takes_second_blank_medium_page \
    --show ZipGraceChecksumBlock.KeepBandClassify.upper_three_index \
    --show ZipGraceChecksumBlock.MixedInputRelease.scan_bounds \
    --show ZipGraceChecksumBlock.MixedInputRelease.absorbed \
    --show ZipGraceChecksumBlock.MixedInputRelease.outer_stack \
    --show ZipGraceChecksumBlock.MixedInputRelease.keep_resources \
    --show ZipGraceChecksumBlock.MixedInputRelease.input_scan_absorbed \
    --show ZipGraceChecksumBlock.MixedInputRelease.releases_mixed_input \
    --show ZipGraceChecksumBlock.MixedInputRelease.mixed_release_pair \
    --show ZipGraceChecksumBlock.MixedInputRelease.transfer_input_release \
    --show ZipGraceChecksumBlock.MixedInputRelease.exits_after_mixed_output \
    --show ZipGraceChecksumBlock.MixedQuietReleasePair.quiet_excludes_input \
    --show ZipGraceChecksumBlock.MixedQuietReleasePair.quiet_release_pair_at \
    --show ZipGraceChecksumBlock.MixedFooterInputRelease.carries_input_release_from_footer \
    --show ZipGraceChecksumBlock.MixedFooterInputRelease.releases_mixed_buffers_from_footer \
    --show ZipGraceChecksumBlock.MixedReferenceBlocks.mixed_literal_word \
    --show ZipGraceChecksumBlock.MixedReferenceBlocks.mixed_end_word \
    --show ZipGraceChecksumBlock.MixedReferenceBlocks.mixed_reference_stream \
    --show ZipGraceChecksumBlock.MixedFixtureContract.mixed_fixture_matches_zlib_contract \
    --show ZipGraceHeapMapFrame.ShortInputLaunch.modeled_short_stdin_reply \
    --show ZipGraceHeapMapFrame.ShortInputLaunch.modeled_stdin_eof \
    --show ZipGraceHeapMapFrame.ShortInputLaunch.launch_reads_selected_short_input \
    --show ZipGraceChecksumBlock.MixedInputLaunch.launch_places_mixed_input_at_decoder \
    --show ZipGraceChecksumBlock.MixedInputAllocation.launch_mixed_calls_decoder_allocator \
    --show ZipGraceChecksumBlock.MixedFirstHeader.mixed_initial_reads_first_fixed_header \
    --show ZipGraceChecksumBlock.MixedDecoderSetup.mixed_decoder_calls_input_sized_allocator \
    --show ZipGraceChecksumBlock.MixedDecoderSetup.mixed_decoder_enters_first_fixed_constructor \
    --show ZipGraceChecksumBlock.FixedFallbackFlow.first_fallback_returns_allocated_block \
    --show ZipGraceChecksumBlock.FixedFirstLiveTable.returned_heap_table_is_live \
    --show ZipGraceChecksumBlock.FixedFirstLiveTable.symbols_entry_keeps_live_table \
    --show ZipGraceChecksumBlock.FixedDecoderHandoff.enters_first_live_symbol_loop \
    --show ZipGraceChecksumBlock.FixedFirstReleaseFacts.first_fixed_release_geometry \
    --show ZipGraceChecksumBlock.FixedFirstReleaseFacts.initialized_release_fields \
    --show ZipGraceChecksumBlock.FixedFirstReleaseFacts.activated_first_page_owner \
    --show ZipGraceChecksumBlock.FixedFirstReleaseFacts.empty_bin_sets_first_page_neighbors \
    --show ZipGraceChecksumBlock.FixedFirstReleaseFacts.first_pop_keeps_release_words \
    --show ZipGraceChecksumBlock.FixedFirstReleaseFacts.cache_handoff_keeps_first_page_release_words \
    --show ZipGraceChecksumBlock.FixedFirstReleaseFacts.first_release_keeps_separate_byte \
    --show GraceZipLinkRegister.Slots.from_launch \
    --show GraceZipLinkRegister.Slots.via_frames \
    --show ZipGraceChecksumBlock.FixedCodeReturn.returns_fixed_code_to_tables \
    --show ZipGraceChecksumBlock.FixedDistanceCodeCall.tables_set_calls_distance_code_set \
    --show GraceZipReturnSlotSyscalls.Guard.restored_return_guard \
    --show GraceZipReturnSlotSyscalls.Guard.linked_pair_epilogue \
    --show GraceZipReturnSlotSyscalls.Guard.guarded_process_return \
    --show GraceZipReturnSlotSyscalls.Guard.single_trace_with_invariant \
    "$ANTT_CACHE_DIR"
