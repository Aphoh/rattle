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
python3 -B "$bundle/pack-elf.py" "$elf" > elf-raw/src/Raw.antt
python3 -B "$bundle/decoder/fixture/quote-main-prefix.py" \
    "$bundle/decoder/fixture/decompress.mir.gz" \
    --check "$bundle/proofs/zip-main-mir-prefix-check/src/Captured.antt"
bash rattle/bootstrap/mounts/generate.sh

cache=$(mktemp -d)
trap 'rm -rf "$cache"' EXIT
ANTT_CACHE_DIR="$cache"
export ANTT_CACHE_DIR
for project in refinement zip-argv-memory-check zip-launch-first-call-check \
    zip-probe-span-check zip-process-early-prefix-check zip-main-mir-prefix-check \
    zip-exit-check zip-svc-check zip-return-slot-syscalls-check zip-read-args-check; do
    (
        cd "rattle/tools/arm64-asm/proofs/$project"
        antt check -j 4 src
    )
done
antt-core --kernel both -j 4 --allow-native-ext nat,char,string \
    --show ZipGraceLaunchMain.launch_reaches_main \
    --show ZipGraceSpanningProbe.runner_grows_spanning_probe \
    --show ZipGraceRetryCompose.launch_main_or_brk_by_growth_limits \
    --show ZipGraceMainFirstCall.first_direct_call \
    --show ZipGraceMainFirstCall.mir_calls_take \
    --show ZipGraceLaunchFirstCall.launch_first_call \
    --show ZipGraceProcessStartup.launch_process_answers_prlimit \
    --show ZipGraceEarlyPrefix.process_launch_reaches_main_or_traps \
    --show ZipGraceEarlyPrefix.process_launch_first_call_or_traps \
    --show ZipGraceMainMirPrefix.Bridge.entered_caller_boundary \
    --show ZipGraceMainMirPrefix.Process.process_with_source \
    --show ZipGraceExit.exits_from_main \
    --show GraceZipWholeSvc.Single.single_from_launch \
    --show GraceZipReturnSlotSyscalls.Connect.returns_after_saved_pair \
    --show ZipGraceReadCall.reaches_read_trap \
    --show ZipGraceReadCall.requests_stdin \
    --show ZipGraceReadCall.returns_from_read_reply \
    --show ZipGraceReadArgs.descriptor_to_read \
    --show ZipGraceReadArgs.Mir.mir_read_count \
    --show ZipGraceReadArgs.Mir.mir_calls_read \
    --show ZipGraceReadArgs.Process.process_read_request \
    --show ZipGraceReadArgs.Process.process_read_return \
    "$ANTT_CACHE_DIR"
