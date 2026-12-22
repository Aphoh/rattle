#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
set -eu

prepare_only=0
kernel_only=0
audit_symbols=0
prepare_cache=0
case "${1:-}" in
    --prepare-cache) prepare_cache=1; shift ;;
    --prepare-only) prepare_only=1; shift ;;
    --kernel-only) kernel_only=1; shift ;;
    --audit-symbols) audit_symbols=1; shift ;;
esac
if [ "$#" -ne 2 ]; then
    echo "Usage: sh $0 [--prepare-only | --prepare-cache | --kernel-only | --audit-symbols] PR30_SOURCE_DIRECTORY DECOMPRESS_ELF" >&2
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
patch --batch --forward --fuzz=0 -p1 < "$bundle/shared-transfer-page-geometry.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/shared-transfer-host-only.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/shared-thread-service.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/shared-no-spawn.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/linked-spawn.patch"
python3 -B "$bundle/quote-mir-spawn.py" "$bundle/decoder/fixture" \
    --check "$bundle/proofs/zip-mir-spawn-check/src/Captured.antt"
python3 -B "$bundle/complete-mir/prepare.py" "$source"
python3 -B "$bundle/optimizer/prepare.py" "$source"
patch --batch --forward --fuzz=0 -p1 < "$bundle/shared-optimizer-mapping.patch"
python3 -B "$bundle/optimizer/issuer.py" "$source"
python3 -B "$bundle/optimizer/propagate.py" "$source"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-first-shared-read-request.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-first-shared-read-reply.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-first-read-rematch.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/shared-anonymous-map-service.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-first-read-pure-resume.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/shared-terminal-at.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/checked-function-body.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/shared-exit-at.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/ordinary-call.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/shared-launch-host.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/shared-size-copy-at.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-refill-call.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/refill-passes.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/refill-predecessor.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/refill-callee.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/refill-postguard.patch"
cp -R "$bundle/shared-refill-overlay/proofs/." rattle/tools/arm64-asm/proofs/
patch --batch --forward --fuzz=0 -p1 < "$bundle/refill-frame-exit.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/refill-catalog.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/shared-sigpipe-at.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-launch-first-read.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-launch-first-eof.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-launch-first-input.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-launch-reads-through-eof.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-empty-input.path.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-empty-return.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-empty-launch.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-empty-cleanup.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-empty-exit.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-native-syscall-requests.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-empty-request-thread-exclusion.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-long-distance-all-symbols.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-distance-row-reuse-and-svc-opcode.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-long-rank-control.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-native-distance-width-loop.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-distance-fill-return.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-distance-fill-reused-table-and-native-code.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-shared-literal-fill-and-long-numbers.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-literal-table-return.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-tables-to-symbols.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-decoded-table-guards-match-codec.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-table-rejection.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-shared-symbols-abi-and-dynamic-refill.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-literal-root-lookup.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-symbol-step.patch"
printf 'pub mod CodecEntryFields\npub mod CodecTableLookup\npub mod DynamicDistanceLookup\npub mod DynamicMatchNumbers\npub mod DynamicMatchOutput\npub mod DynamicMatchStart\npub mod DynamicMatchToCopy\npub mod DynamicNearMatch\npub mod NativeDistanceSubtable\npub mod SymbolsNearOutput\npub mod SymbolsNearResume\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicMatchStream\npub mod DynamicNearStream\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod NativeScalarMatchGuard\npub mod NativeScalarMatchByte\npub mod ScalarMatchHistory\npub mod NativeScalarMatchLoop\npub mod NativeScalarMatchEdges\npub mod SymbolsScalarResume\npub mod DynamicMatchFrame\npub mod DynamicNativeStream\npub mod DynamicScalarMatch\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod NativeFarCopySites\npub mod NativeFarCopyChunk\npub mod NativeFarSpillPrelude\npub mod NativeFarWritePrelude\npub mod NativeFarCopyHalf\npub mod NativeFarMatchEdges\npub mod FarMatchHistory\npub mod NativeFarMatchLap\npub mod NativeFarMatchLoop\npub mod SymbolsFarResume\npub mod SymbolsWindowCopyResume\npub mod DynamicMatchDecode\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicMatchReturn\npub mod DynamicMatchFull\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicMatchBadHistory\npub mod DynamicDistanceRejection\npub mod DynamicMatchCodecReject\npub mod DynamicMatchReject\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicSlowReloop\npub mod DynamicFastEntry\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicFastLiteral\npub mod DynamicLiteralCodec\npub mod DynamicFastLiteralStream\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicFastSetup\npub mod DynamicFastLoop\npub mod DynamicFastRun\npub mod DynamicFastCallRun\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod NativeFastShortDispatch\npub mod FastSymbolsRepeatCall\npub mod FastSymbolsRepeatResume\npub mod FastSymbolsRepeatLeaf\npub mod NativeFastMatchResume\npub mod DynamicFastNearMatch\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod NativeFastShortCopyPrelude\npub mod NativeFastShortCopy\npub mod NativeFastShortCopyResume\npub mod FastShortMatchHistory\npub mod DynamicFastShortMatch\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicFastDistanceReject\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod NativeFastFarEdges\npub mod NativeFastFarSpillPrelude\npub mod NativeFastFarWritePrelude\npub mod NativeFastFarCopyHalf\npub mod NativeFastFarMatchLap\npub mod StagedFarMatchLoop\npub mod NativeFastFarMatchLoop\npub mod DynamicFastFarMatch\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicFastLoopAfterMatch\npub mod DynamicFastMatchLoopStep\npub mod DynamicFastSymbols\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicFastContinuation\npub mod DynamicFastFromMore\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicRefillAfterFast\npub mod DynamicFastRefillRun\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod SymbolsRefillRepeat\npub mod SymbolsFillLastSetup\npub mod SymbolsFillLastInit\npub mod SymbolsFillLastReturn\npub mod SymbolsFillLastFull\npub mod SymbolsFillLastCallsite\npub mod DynamicRefilledSymbols\npub mod DynamicReadAfterFast\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicSlowBlockEnd\npub mod DynamicSlowShortage\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicSymbolsMore\npub mod DynamicSlowLiteral\npub mod DynamicSlowFromMore\npub mod DynamicSlowLiteralReloop\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicSlowLiteralFull\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicMatchEffects\npub mod DynamicSlowMatch\npub mod DynamicSlowMatchReloop\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicSlowDispatch\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicFastMoreStep\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicSymbolsIteration\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicSymbolsLoop\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod SymbolsCallerSite\npub mod SymbolsCallerCopy\npub mod SymbolsCallerReturn\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod NativeFastMatchLength\npub mod NativeFastDistanceSymbol\npub mod NativeFastMatchDistance\npub mod DynamicFastMatchNumbers\npub mod NativeFastMatchHistory\npub mod NativeFastDistanceConsume\npub mod NativeFastMatchPreload\npub mod DynamicFastMatchOutput\npub mod NativeFastCopySites\npub mod NativeFastCopyChunk\npub mod NativeFastBulkDispatch\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod NativeFastTerminalReturn\npub mod NativeFastErrorReply\npub mod NativeFastErrorReturn\npub mod FixedSymbolsFastErrorToCaller\npub mod FixedSymbolsFastOuterContext\npub mod DynamicFastNonliteral\npub mod DynamicFastMainReject\npub mod NativeFastDistanceRoot\npub mod NativeFastDistanceLinked\npub mod DynamicFastDistance\npub mod DynamicFastMatchDispatch\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod NativeFastNonliteralGate\npub mod NativeFastEndReply\npub mod NativeFastTerminalCopy\npub mod NativeFastEndReturn\npub mod DynamicFastDispatch\npub mod DynamicFastEnd\npub mod FixedSymbolsFastEndToCaller\npub mod DynamicFastBlockEnd\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicFastSlowHandoff\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicFastLinkedTable\npub mod DynamicFastCodecSelection\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicFastBoundary\npub mod DynamicFastBudgetRun\npub mod DynamicFastProcessPrefix\npub mod NativeFastLiteralSubtable\npub mod DynamicFastLinkedSelect\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod NativeLiteralSubtable\npub mod DynamicLiteralLookup\npub mod DynamicLiteralCount\npub mod DynamicLiteralStep\npub mod DynamicLiteralMirArithmetic\npub mod DynamicLiteralMirRequest\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicLiteralStore\npub mod DynamicLiteralWriteStep\npub mod DynamicLiteralStream\npub mod DynamicLiteralFrame\npub mod DynamicLiteralReturn\npub mod DynamicShortExhaustion\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod LongDistanceExtrasCheck\npub mod LongDistanceExtrasRun\npub mod LongDistanceReuseEntry\npub mod ResolvedLongDistanceInsert\npub mod LongDistanceReuseRun\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod LongRankGate\npub mod LongRankWord\npub mod LongWidthAdvance\npub mod LongRankControl\npub mod LongRootChoice\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod LongDistanceRankStep\npub mod LongDistanceWidthLoop\npub mod LongDistanceAllWidths\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod ShortDistanceSlotBridge\npub mod InitialDistanceCodecTable\npub mod LongDistanceEnter\npub mod DecodedDistanceComplete\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DecodedCanonicalCode\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DecodedLiteralShortFill\npub mod LongNumbersCheck\npub mod LongNumbersRun\npub mod FixedFillEntryContract\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DecodedCodecFillReturn\npub mod DecodedLiteralComplete\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DecodedFillPair\npub mod DecodedPairToSymbols\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DecodedTableGuardContract\npub mod DecodedTablesFromReturn\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicTablesRejected\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicSymbolsRefillEntry\npub mod DecodedTablesToRefill\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicSymbolsWideRoot\npub mod DynamicLiteralRootKind\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-decoded-symbols-effects.patch"
printf 'pub mod DynamicSymbolsInvocation\npub mod DecodedPairSymbolsBlock\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DecodedCodesSymbolsBlock\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicSymbolsBlockDispatch\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod PureCallPermissions\npub mod DynamicCodeBlockNative\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DecodedHistogramReturn\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DecodedSliceReturn\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-paired-decoded-code-measurements.patch"
printf 'pub mod DecodedSlicePair\npub mod DecodedSliceBlock\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicHclenSliceFacts\npub mod DynamicHclenPairInput\npub mod DynamicHclenBlockFromLengths\npub mod DynamicHclenBlockNative\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicHclenCallerStorage\npub mod DynamicHclenTableFrame\npub mod HclenCodeFrameStorage\npub mod DynamicHclenBlockBacking\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicHclenReservedEntry\npub mod ReservedCodeSetStack\npub mod PureTracePrefixes\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicHclenHistogramReturn\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicTripleShortCall\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-short-refill-shared-computation.patch"
printf 'pub mod FillLastCore\npub mod FillLastScratchInput\npub mod FillLastScratchSetup\npub mod DynamicTripleFillLastEntry\npub mod DynamicTripleFillLastReturn\npub mod DynamicTripleFillLastFull\npub mod DynamicTripleShortNative\npub mod DynamicTripleShortDecision\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicTripleFrame\npub mod DynamicTripleMixedRefill\npub mod DynamicTriplesMixedLoop\npub mod DynamicHclenWidthHeader\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicHclenCountHeader\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod CountedPureSteps\npub mod ReadOnlyInstruction\npub mod ReadOnlyTraceReplay\npub mod DynamicHeaderRefillEntry\npub mod DynamicHeaderWideCommit\npub mod DynamicHeaderWideLoad\npub mod DynamicHeaderWideRefill\npub mod DynamicHeaderFailure\npub mod DynamicHeaderResolution\npub mod DynamicHeaderShortCall\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod ShortFillCaller\npub mod DynamicHeaderShortRefill\npub mod DynamicTableDispatch\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicCachedHeader\npub mod DynamicAllocatedHeader\npub mod DynamicTableInstall\npub mod DynamicHeaderProcess\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod HclenHeaderHandoff\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicHeaderToBlock\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod HclenReachedBlockBacking\npub mod HclenReservedBlockHandoff\npub mod DynamicTableConstructorEntry\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicTablePair\npub mod DynamicTableMissFlow\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicMissHeaderFrame\npub mod DynamicAllocatedStorage\npub mod DynamicHeapHeaderHandoff\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod HclenLengthCallerBacking\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod HclenBlockCallerFrame\npub mod HclenHeaderCallerFrame\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicBlockCodec\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DynamicStreamCodec\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
printf 'pub mod DecodedFinalHeader\n' >> rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src/Lib.antt
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-symbols-header-frames.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-final-header.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-stream-step.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-caller-memory.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-cached-block.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-allocated-block.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-block-process.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-next-wide-header.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-next-short-header.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-final-cache-release.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-shared-local-release.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-shared-release-stores.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-shared-quiet-retirement.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-trailer-exit.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-both-cache-release-and-stream.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-reject-coded-trailer.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-rejected-input-exit.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-stored-and-dynamic-stream-steps.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-fixed-literal-stream-step.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-common-header-and-stored-rejection.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-fixed-native-symbol-tables.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-shared-fixed-symbol-loop.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-caller-and-fixed-stream.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-warm-fixed-stream.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-stored-payload-guards.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-stored-short-length-and-empty.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-stored-native-input-fields.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-complete-stored-dispatch.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-stored-header-and-cache-continuation.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-coded-symbol-exit-memory.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-coded-next-header-backing.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-linked-fixed-cache-reentry.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-first-fixed-native-reentry.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-native-dynamic-cache-reentry.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-native-dynamic-header-reentry.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-native-dynamic-cache-and-heap-reentry.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-linked-header-refill-backing.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-coded-locals-and-following-header.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-linked-header-dispatch-and-stored-continuation.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-following-header.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-first-fixed-following-header.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-live-caches.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-to-fixed-blocks.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-from-parsed-header.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-stored-from-parsed-header.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-fixed-loop-from-parsed-header.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-optional-fixed-cache.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-decoder-block-progress.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-native-stream-transitions.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-dynamic-native-stream-transition.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-native-decoder-block-induction.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-native-cold-cache-allocator-entry.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-native-warm-cache-table-return.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-native-mir-table-heap-encoding.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-native-cold-cache-installation.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-native-cold-dynamic-stream-step.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-native-cold-fixed-stream-step.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-native-fixed-cold-transition.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-native-first-fixed-decoder-invariant.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-native-first-cache-miss-stream-steps.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-native-next-medium-page-scan.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-shared-mapping-and-next-page-activation.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-third-page-geometry-and-reset.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-third-page-queue-and-attach-return.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-third-page-owned-mir-table-return.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-later-cache-native-stream-transitions.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-reached-initial-warm-allocation.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-warm-placement-and-occupied-bin.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-occupied-page-search.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/grace-live-page-extension.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/shared-linux-unmap-dispatch.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/whole-mapping-evidence.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/host-reservation-and-source-policy.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/host-heap-and-pruning.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/reservation-invariant.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/host-remap-and-alignment.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/native-retained-unmap.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/process-mapping-budget.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/shared-runtime-step-obligations.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/reached-munmap-replies.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/reached-runtime-services.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/reached-host-pages.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/ordinary-step-reservations.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/local-use-reservations.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/release-protocol-width.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/linked-page-replies.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/release-reply-simulation.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/table-constructor-binding.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/table-caller-slot.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/copy-functions-reaches.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/inline-stack-overflow.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/table-success-shared.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/table-function-exit.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/frozen-table-symbol.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/mapping-budget-dispatch.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/whole-release-initial-core.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/all-map-charts.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/prepared-entry-at.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/reachable-runtime-symbols.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/frozen-routines-pruning-and-thread-prefix.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/shared-width-claim-and-pruning.patch"
patch --batch --forward --fuzz=0 -p1 < "$bundle/linked-map-request-and-grant.patch"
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
python3 -B "$bundle/proofs/zip-checksum-block-check/prepare-long-ownership.py" "$source" \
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
(
    cd rattle/build/mounts/linux
    printf '%s\n' 'pub mod MappingAudit' >> src/Lib.antt
    printf '%s\n' 'pub from Rattle.linux.specs.Lemmas.Executable use is_executable' 'pub from Rattle.linux.specs.Lemmas.Follows.Mapping.Map use provides_mmap' > src/MappingAudit.antt
    printf '%s\n' 'pub from RattleThreads.Proofs.Steps.HostPages use grants_at, releases_at, retires_empty_at, remaps_at' >> src/MappingAudit.antt
    printf '%s\n' 'pub from RattleThreads.Proofs.Sharing.Storage use on_local_keeping' 'pub from RattleThreads.Proofs.Sharing.Transfers use on_send_keeping, on_fill_keeping' >> src/MappingAudit.antt
    printf '%s\n' 'pub from RattleThreads.Proofs.Solo.Obeys use has_protocol' >> src/MappingAudit.antt
    printf '%s\n' 'pub from RattleThreads.Proofs.Solo.Routines use unmap_plan' >> src/MappingAudit.antt
    printf '%s\n' 'pub from RattleThreads.Proofs.Steps.Settle use settle' >> src/MappingAudit.antt
    printf '%s\n' 'pub from RattleThreads.Proofs.Steps.HostPages use reservation_alignment, grant_reply_at, release_reply_at, remap_reply_at' >> src/MappingAudit.antt
    printf '%s\n' 'pub from RattleThreads.Proofs.Steps.Pages use follows_whole_release_at' >> src/MappingAudit.antt
    printf '%s\n' 'pub from RattleThreads.Proofs.SharingLaws use without_pages_at' >> src/MappingAudit.antt
    antt check -j "$jobs" src/MappingAudit.antt
)
(
    cd rattle/logic/sep
    printf '%s\n' 'pub mod WholeMappingAudit' >> src/Lib.antt
    printf '%s\n' 'mod WholeMappingAudit {𝓁} where' \
        'pub from RattleSep.State.Allocating {𝓁} use allocation_names_whole_mapping' > src/WholeMappingAudit.antt
    antt check -j "$jobs" src/WholeMappingAudit.antt
)
(
    cd rattle/compiler/backend/passes/common/theory
    antt check -j "$jobs" src/Proofs/Programs/Theorem.antt
)
(
    cd rattle/logic/statements
    printf '%s\n' 'pub mod WholeReleaseVerdictAudit' >> src/Lib.antt
    printf '%s\n' 'pub from RattleStatements.Linking.Staged.Program {0, 0, 0} use staged_is_correct' > src/WholeReleaseVerdictAudit.antt
    antt check -j "$jobs" src/WholeReleaseVerdictAudit.antt
)
(
    cd rattle/compiler/backend/passes/prune/theory
    printf '%s\n' 'pub mod WholeReleasePruningAudit' >> src/Lib.antt
    printf '%s\n' \
        'pub from RattlePruning.Proofs.Theorem use pruning_preserves_whole_releases, pruning_explains_at' \
        'pub from RattlePruning.Proofs.Checking use pruned_by_list' > src/WholeReleasePruningAudit.antt
    antt check -j "$jobs" src/WholeReleasePruningAudit.antt
)
(
    cd rattle/build/mounts/runtime_theory
    printf '%s\n' 'pub mod RuntimeAudit' >> src/Lib.antt
    printf '%s\n' 'pub from Rattle.runtime_theory.specs.Lemmas.Routines use runtime_has_stubs' > src/RuntimeAudit.antt
    antt check -j "$jobs" src/RuntimeAudit.antt
)
for project in refinement zip-mir-spawn-check zip-complete-mir-check zip-optimizer-check zip-native-attempt-check zip-argv-memory-check zip-tls-check zip-startup-return-check \
    zip-process-main-tail-check zip-launch-main-check zip-deterministic-startup-check zip-launch-first-call-check \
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
if [ "$prepare_cache" -eq 1 ]; then
    exit 0
fi
sh "$bundle/replay-closure.sh" "$cache" "$source/antt" "$jobs" "$kernel_only"
