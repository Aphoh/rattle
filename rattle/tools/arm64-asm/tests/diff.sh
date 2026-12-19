#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Build each program in diff/, and the repo's thread programs, for AArch64,
# and record what the MIR interpreter prints and how its run ends. Copy
# OUTPUT_DIR to AArch64 Linux and run run-diff.sh there to compare.
set -euo pipefail
export LC_ALL=C

if [[ $# != 2 ]]; then
    echo "usage: $0 LIBRARY_ARTIFACT_DIR OUTPUT_DIR" >&2
    exit 2
fi

tests=$(cd "$(dirname "$0")" && pwd)
library=$1
out=$2
# Each step sees the target as AArch64.
rattle=("$tests/rattle-aarch64")
driver=$tests/../arm64
crates=(core os access global alloc heap std)

mkdir -p "$out"
args=(--library-crates core,os,access,heap,global,alloc,std)
for dep in core access std; do
    args+=(--interface "$library/$dep.interface" --codegen-interface "$library/$dep.codegen-interface")
done
mirs=() bodies=()
for crate in "${crates[@]}"; do
    mirs+=("$library/$crate.mir")
    bodies+=("$library/$crate.rtb")
    [[ -s $library/$crate.mir ]] || {
        echo "$library/$crate.mir is missing; build it with the mir step" >&2
        exit 1
    }
done

# NAME SOURCE
check() {
    local name=$1 source=$2 status
    "${rattle[@]}" mir "${args[@]}" --crate-name "$name" --output "$out/$name.mir" "$source"
    "${rattle[@]}" interpret "${args[@]}" --crate-name "$name" --output "$out/$name.outcome" \
        "${mirs[@]}" "$out/$name.mir" \
        > "$out/$name.expected" 2> /dev/null
    case $(head -n 1 "$out/$name.outcome") in
        "returned "*|"exited "*) status=$(head -n 1 "$out/$name.outcome"); status=${status##* } ;;
        "aborted: "*) status=trap ;;
        *) echo "$name: the interpreter ended with: $(cat "$out/$name.outcome")" >&2; exit 1 ;;
    esac
    echo "$status" > "$out/$name.status"
    "${rattle[@]}" bodies "${args[@]}" --crate-name "$name" --output "$out/$name.rtb" "$source"
    "$driver" --whole -o "$out/$name" "$out/$name.rtb" "${bodies[@]}"
}

for source in "$tests"/diff/*.rt; do
    check "$(basename "$source" .rt)" "$source"
done
# notices also passes, but the interpreter can't run it.
repo=$tests/../../..
for name in atomics deferred detaching handles lazy locks orphans parking pointers timeouts turns widths; do
    check "threads_$name" "$repo/tests/library/threads/$name.rt"
done
# 128-bit arithmetic and the Rust dialect's casts between floats and 128-bit integers.
for name in dialect/numbers language/wide; do
    check "${name/\//_}" "$repo/tests/$name/src/main.rt"
done
for name in branch counted late; do
    check "destructors_$name" "$repo/tests/programs/destructors/$name/src/main.rt"
done
for name in io/copying io/many_readers io/standard io/streams io/unknown_codes net/addresses \
    process/exit time/clocks time/seconds time/spans; do
    check "${name/\//_}" "$repo/tests/library/$name.rt"
done

# NAME SOURCE: a program that makes calls the interpreter doesn't have, so it
# expects the output of its x86-64 test. It gets a folder of its own as its
# argument. A REASON is why gVisor, which Modal uses, can't run it as Linux does.
golden() {
    local name=$1 source=$2 output
    output=${source%.*}.stdout
    [[ -e $output ]] || output=${source%.*}.output
    if [[ -e $output ]]; then cp "$output" "$out/$name.expected"; else : > "$out/$name.expected"; fi
    echo 0 > "$out/$name.status"
    : > "$out/$name.scratch"
    [[ -z ${3-} ]] || echo "$3" > "$out/$name.gvisor"
    "${rattle[@]}" bodies "${args[@]}" --crate-name "$name" --output "$out/$name.rtb" "$source"
    "$driver" --whole -o "$out/$name" "$out/$name.rtb" "${bodies[@]}"
}
for name in io/descriptors io/extensions io/failed_writes io/pipes io/threads net/empty \
    net/parsing net/patterns net/threads paths/copies paths/empty \
    paths/every_short_path paths/flags paths/listing paths/long paths/owners paths/paths \
    paths/shared paths/to_end paths/tree; do
    golden "${name/\//_}" "$repo/tests/library/$name.rt"
done
golden target "$tests/diff/target.rt"
# Only a `.rs` file may test `cfg(target_arch)`.
golden target_arch "$tests/diff/target_arch.rs"
golden net_sockets "$repo/tests/library/net/sockets.rt" "it has no IPv6 loopback address"
golden net_options "$repo/tests/library/net/options.rt" "its multicast options differ from Linux's"
golden paths_attributes "$repo/tests/library/paths/attributes.rt" "it keeps times before 1970 wrongly"

# The interpreter has no stack limit, so the stack programs from tests/config
# expect what the x86-64 backend gives under each `ulimit -s`.
for program in in_main in_thread deeper; do
    "${rattle[@]}" bodies "${args[@]}" --crate-name "$program" --output "$out/$program.rtb" \
        "$repo/tests/config/$program.rt"
    "$driver" --whole -o "$out/$program.bin" "$out/$program.rtb" "${bodies[@]}"
done
while read -r program case limit status; do
    name=stack_${program}_$case
    cp "$out/$program.bin" "$out/$name"
    : > "$out/$name.expected"
    echo "$limit" > "$out/$name.ulimit"
    echo "$status" > "$out/$name.status"
done <<'CASES'
in_main overflows 512 overflow
in_main has_no_room_to_start 64 overflow
in_main finishes 8192 0
in_main has_no_limit unlimited 0
in_thread overflows 512 overflow
in_thread finishes 8192 0
in_thread fits_the_default unlimited 0
deeper overflows 8192 overflow
deeper finishes 131072 0
CASES
cp "$tests/run-diff.sh" "$out/"
