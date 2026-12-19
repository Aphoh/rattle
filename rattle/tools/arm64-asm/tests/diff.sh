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
rattle=${RATTLE:-rattle}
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
    "$rattle" mir "${args[@]}" --crate-name "$name" --output "$out/$name.mir" "$source"
    "$rattle" interpret "${args[@]}" --crate-name "$name" --output "$out/$name.outcome" \
        "${mirs[@]}" "$out/$name.mir" \
        > "$out/$name.expected" 2> /dev/null
    case $(head -n 1 "$out/$name.outcome") in
        "returned "*|"exited "*) read -r _ status < "$out/$name.outcome" ;;
        "aborted: "*) status=trap ;;
        *) echo "$name: the interpreter ended with: $(cat "$out/$name.outcome")" >&2; exit 1 ;;
    esac
    echo "$status" > "$out/$name.status"
    "$rattle" bodies "${args[@]}" --crate-name "$name" --output "$out/$name.rtb" "$source"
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
for name in branch counted late; do
    check "destructors_$name" "$repo/tests/programs/destructors/$name/src/main.rt"
done
cp "$tests/run-diff.sh" "$out/"
