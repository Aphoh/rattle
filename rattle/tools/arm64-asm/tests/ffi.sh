#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Build the programs that call C or that C calls, linking gcc's AAPCS64 code.
# They are ffi/*.rt, whose output is in ffi/*.expected, and the C-boundary
# tests in tests/ffi, which check themselves and exit with 0. Copy OUTPUT_DIR
# to AArch64 Linux and run run-diff.sh there.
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
cc=${CC:-aarch64-linux-gnu-gcc}
driver=$tests/../arm64
upstream=$tests/../../../tests/ffi

mkdir -p "$out"
args=(--library-crates core,os,access,heap,global,alloc,std)
for dep in core std; do
    args+=(--interface "$library/$dep.interface" --codegen-interface "$library/$dep.codegen-interface")
done
bodies=()
for crate in core os access global alloc heap std; do
    bodies+=("$library/$crate.rtb")
done

# NAME SOURCE C_SOURCE...
build() {
    local name=$1 source=$2 objects=() c
    shift 2
    for c in "$@"; do
        objects+=("$out/$name.$(basename "$c" .c).o")
        "$cc" -O2 -c -o "${objects[-1]}" "$c"
    done
    "$rattle" bodies "${args[@]}" --crate-name "$name" --output "$out/$name.rtb" "$source"
    "$driver" --whole -o "$out/$name" "$out/$name.rtb" "${bodies[@]}" "${objects[@]}"
}

for source in "$tests"/ffi/*.rt; do
    name=$(basename "$source" .rt)
    build "$name" "$source" "${source%.rt}.c"
    cp "${source%.rt}.expected" "$out/$name.expected"
    echo 0 > "$out/$name.status"
done
for name in called transparent two_words values wide_results; do
    build "$name" "$upstream/$name/src/main.rt" "$upstream/$name"/*.c
    : > "$out/$name.expected"
    echo 0 > "$out/$name.status"
done
cp "$tests/run-diff.sh" "$out/"
