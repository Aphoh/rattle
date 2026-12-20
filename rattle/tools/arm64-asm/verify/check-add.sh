#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
set -eu

# The runtime programs' images are checked against their ELFs when those are given. With LISTING
# (compiler/cli/listing's executable) and BODIES (a folder of the programs' `.rtb` files) set, so is
# the MIR quoted in proofs/quoted. HELLO10_ELF and ARITH10_ELF are the PR #10 builds, which the
# startup proofs still cover (HelloImage10, ArithImage10).
if [ "$#" -ne 1 ] && [ "$#" -ne 3 ] && [ "$#" -ne 5 ]; then
    echo "usage: sh $0 ADD_ELF [HELLO_ELF ARITH_ELF [HELLO10_ELF ARITH10_ELF]]" >&2
    exit 2
fi

verify=$(CDPATH='' cd "$(dirname "$0")" && pwd)
python3 -B "$verify/bind-add.py" "$1"
python3 -B "$verify/image-antt.py" "$1" --check "$verify/../proofs/src/AddImage.antt"
if [ "$#" -ge 3 ]; then
    python3 -B "$verify/image-antt.py" "$2" --check "$verify/../proofs/src/HelloImage.antt"
    python3 -B "$verify/image-antt.py" "$3" --check "$verify/../proofs/src/ArithImage.antt"
fi
if [ "$#" -eq 5 ]; then
    python3 -B "$verify/image-antt.py" "$4" --check "$verify/../proofs/src/HelloImage10.antt"
    python3 -B "$verify/image-antt.py" "$5" --check "$verify/../proofs/src/ArithImage10.antt"
fi
if [ "${LISTING:-}" ] && [ "${BODIES:-}" ]; then
    for program in arith hello; do
        name=$(printf %s "$program" | sed 's/^./\U&/')
        (cd "$BODIES" && CHECK=1 sh "$verify/../proofs/quoted/quote.sh" "$LISTING" "$name" "$program.rtb" \
            core.rtb os.rtb access.rtb heap.rtb global.rtb alloc.rtb std.rtb)
    done
fi

cache=$(mktemp -d)
trap 'rm -rf "$cache"' EXIT
ANTT_CACHE_DIR="$cache/arm64"
export ANTT_CACHE_DIR
cd "$verify/../proofs"
antt check -j 4 src
antt-core --kernel both -j 4 --allow-native-ext nat \
    --show AArch64.Proofs.Add.add_returns --show Arm64.AddStart.add_exits --show Arm64.AddProcess.add_process \
    --show Arm64.RuntimeProcess.hello_process --show Arm64.RuntimeProcess.arith_process \
    --show Arm64.TwoThreadProcess.two_thread_process --show Arm64.TwoThreadProcess.two_thread_sigpipe_ignored \
    --show Arm64.TwoThreadProcess.two_thread_interleaved --show Arm64.TwoThreadProcess.two_thread_sigkill \
    --show Arm64.TwoThreadTheorems.two_thread_any_schedule_safe --show Arm64.TwoThreadTheorems.two_thread_fair_exits \
    --show Arm64.RtRun.wake_steps --show Arm64.RtRun.timed_steps --show Arm64.RtRun.yield_steps \
    --show Arm64.RtReturn.wake_runs --show Arm64.RtReturn.wake_end --show Arm64.RtReturn.timed_runs \
    --show Arm64.RtReturn.wait_end --show Arm64.RtReturn.yield_runs --show Arm64.RtReturn.yield_end "$ANTT_CACHE_DIR"

cd mir
ANTT_CACHE_DIR="$cache/mir"
antt check -j 4 src
antt-core --kernel both -j 4 --allow-native-ext nat,char,string \
    --show Arm64Mir.add_agrees "$ANTT_CACHE_DIR"

cd ../refinement
ANTT_CACHE_DIR="$cache/refinement"
antt check -j 4 src
antt-core --kernel both -j 4 --allow-native-ext nat,char,string \
    --show Arm64Refinement.Processor.aarch64 --show Arm64Refinement.Processor.is_model_step \
    --show Arm64Refinement.Tests.adds --show Arm64Refinement.Tests.steps \
    --show Arm64Refinement.AddFunction.add_implements --show Arm64Refinement.Atomic.steps \
    --show Arm64Refinement.Atomic.swaps --show Arm64Refinement.Atomic.needs_update \
    --show Arm64Refinement.Atomic.needs_its_word --show Arm64Refinement.AddExecutable.add_compiled \
    --show Arm64Refinement.HelloExecutable.hello_compiled --show Arm64Refinement.ArithExecutable.arith_compiled --show Arm64Refinement.ArithMir.has_main \
    --show Arm64Refinement.ArithMir.has_signature --show Arm64Refinement.HelloGrounded.hello_grounded \
    --show Arm64Refinement.HelloGrounded.hello_mir_compiled --show Arm64Refinement.RtWake.wake_call \
    --show Arm64Refinement.RtWake.wait_call --show Arm64Refinement.RtWake.wakes_all \
    --show Arm64Refinement.MultiLinux.exited_is_final --show Arm64Refinement.RtReturned.wake_returned \
    --show Arm64Refinement.RtReturned.wait_returned --show Arm64Refinement.RtReturned.yield_returned \
    --show Arm64Refinement.RtKept.kept_return "$ANTT_CACHE_DIR"
