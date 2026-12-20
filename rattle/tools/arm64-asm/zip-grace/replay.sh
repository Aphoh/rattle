#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
set -eu

if [ "$#" -ne 2 ]; then
    echo "Usage: sh $0 PR30_SOURCE_DIRECTORY DECOMPRESS_ELF" >&2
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
bash rattle/bootstrap/mounts/generate.sh

cache=$(mktemp -d)
trap 'rm -rf "$cache"' EXIT
ANTT_CACHE_DIR="$cache"
export ANTT_CACHE_DIR
for project in refinement zip-argv-memory-check zip-launch-first-call-check \
    zip-probe-span-check zip-process-early-prefix-check zip-main-mir-prefix-check \
    zip-first-allocator-check zip-allocator-mir-check zip-after-first-allocator-check \
    zip-null-keep-check zip-keep-bridge-check zip-map-success-bridge-check zip-map-full-mir-check \
    zip-heap-map-frame-check zip-map-live-gate-check zip-deterministic-prefix-check \
    zip-exit-check zip-svc-check zip-return-slot-syscalls-check zip-read-args-check \
    zip-write-call-check zip-heap-map-refusal-scan-check; do
    (
        cd "rattle/tools/arm64-asm/proofs/$project"
        antt check -j 4 src
    )
done
antt-core --kernel both -j 4 --allow-native-ext nat,char,string \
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
    --show ZipGraceReadArgs.Process.appends_read_reply \
    --show ZipGraceWriteCall.Process.process_requests_stdout \
    --show ZipGraceWriteCall.Process.process_resumes_stdout \
    --show ZipGraceHeapMapRefusalScan.LaunchRetry.launch_two_refusals_or_startup_traps \
    --show ZipGraceRunnerPrefix.launch_runner_first_iteration_without_retry \
    --show ZipGraceExit.exits_from_main \
    --show GraceZipWholeSvc.Single.single_from_launch \
    --show GraceZipReturnSlotSyscalls.Connect.returns_after_saved_pair \
    --show ZipGraceReadArgs.Process.process_eof_calls_decoder \
    --show ZipGraceReadArgs.AllocationAbort.allocation_failure_traps \
    --show ZipGraceReadArgs.DecodeMir.paired_decode_call \
    --show ZipGraceReadArgs.DecodeSizeMir.paired_decoder_first_allocation \
    --show ZipGraceReadArgs.DecodeSizeMir.source_calls_sized_allocator \
    "$ANTT_CACHE_DIR"
