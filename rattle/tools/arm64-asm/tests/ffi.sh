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
# Each step sees the target as AArch64.
rattle=("$tests/rattle-aarch64")
cc=${CC:-aarch64-linux-gnu-gcc}
driver=$tests/../arm64
upstream=$tests/../../../tests/ffi

mkdir -p "$out"
args=(--library-crates core,os,access,heap,global,alloc,std)
for dep in core access std; do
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
    "${rattle[@]}" bodies "${args[@]}" --crate-name "$name" --output "$out/$name.rtb" "$source"
    "$driver" --whole -o "$out/$name" "$out/$name.rtb" "${bodies[@]}" "${objects[@]}"
}

for source in "$tests"/ffi/*.rt; do
    name=$(basename "$source" .rt)
    build "$name" "$source" "${source%.rt}.c"
    cp "${source%.rt}.expected" "$out/$name.expected"
    echo 0 > "$out/$name.status"
done
for name in called callbacks transparent two_words values wide_results; do
    build "$name" "$upstream/$name/src/main.rt" "$upstream/$name"/*.c
    : > "$out/$name.expected"
    echo 0 > "$out/$name.status"
done
# NAME STATUS: C calls Rattle at awkward times, and the program checks itself.
# signals isn't here: its generic recursion needs shared code, which this backend lacks.
for test in early:trap endless:overflow late_return:0 main_ends:0; do
    name=${test%%:*}
    build "$name" "$upstream/$name/src/main.rt" "$upstream/$name"/*.c
    : > "$out/$name.expected"
    echo "${test#*:}" > "$out/$name.status"
done
# large's C array is 3 GB, which x86-64's medium model puts in .lbss. AArch64
# has no medium model, so the large one reaches it, from .lbss.
large_c=$out/large.room.o
"$cc" -O2 -fno-pie -mcmodel=large -c -o "$large_c" "$upstream/large/room.c"
"${cc%gcc}objcopy" --rename-section .bss=.lbss "$large_c"
"${rattle[@]}" bodies "${args[@]}" --crate-name large --output "$out/large.rtb" "$upstream/large/src/main.rt"
"$driver" --whole -o "$out/large" "$out/large.rtb" "${bodies[@]}" "$large_c"
: > "$out/large.expected"
echo 42 > "$out/large.status"
build libc "$upstream/libc/src/main.rt"
: > "$out/libc.expected"
echo 0 > "$out/libc.status"
# Each has C change the environment before `main`, which counts its arguments.
for name in cleared replaced; do
    build "$name" "$upstream/environment/src/main.rt" "$upstream/environment/$name.c"
    : > "$out/$name.expected"
    echo 0 > "$out/$name.status"
    echo REMOVED=1 > "$out/$name.variables"
    : > "$out/$name.scratch"
done
# It copies values of 2.2 GB on the stack, so it needs 16 GiB or so.
if [[ ${LARGE_VALUES-} == 1 ]]; then
    build large_values "$upstream/large_values/src/main.rt" "$upstream/large_values/values.c"
    : > "$out/large_values.expected"
    echo 42 > "$out/large_values.status"
    echo unlimited > "$out/large_values.ulimit"
    echo "its main stack can't grow past 128 MiB" > "$out/large_values.gvisor"
fi
# The Rust boundary: rustc builds a crate's shims, with the Rust code that
# they call, into a static library.
rust_target=${RUST_TARGET:-aarch64-unknown-linux-gnu}
# NAME SOURCE RUST_CRATE RUST_SOURCE
build_rust() {
    local name=$1 source=$2 crate=$3 code=$4
    rustc --edition 2024 --crate-type rlib --crate-name "$crate" --target "$rust_target" -O \
        -o "$out/lib$crate.rlib" "$code"
    "${rattle[@]}" shims "${args[@]}" --crate-name "$name" --output "$out/$name.shims.rs" "$source"
    rustc --edition 2024 --crate-type staticlib --crate-name "${name}_shims" --target "$rust_target" -O \
        --extern "$crate=$out/lib$crate.rlib" -o "$out/lib${name}_shims.a" "$out/$name.shims.rs"
    "${rattle[@]}" bodies "${args[@]}" --crate-name "$name" --output "$out/$name.rtb" "$source"
    "$driver" --whole -o "$out/$name" "$out/$name.rtb" "${bodies[@]}" "$out/lib${name}_shims.a"
}
build_rust rust "$upstream/rust/src/main.rt" helpers "$upstream/rust/helpers.rs"
: > "$out/rust.expected"
echo 0 > "$out/rust.status"
build_rust handles "$upstream/rust/handles/src/main.rt" code "$upstream/rust/handles/code.rs"
: > "$out/handles.expected"
echo 42 > "$out/handles.status"
# Its shims call no Rust crate, and its C helpers are linked beside them.
"${rattle[@]}" shims "${args[@]}" --crate-name verdict --output "$out/verdict.shims.rs" \
    "$upstream/verdict/src/main.rt"
rustc --edition 2024 --crate-type staticlib --crate-name verdict_shims --target "$rust_target" -O \
    -o "$out/libverdict_shims.a" "$out/verdict.shims.rs"
"$cc" -O2 -c -o "$out/verdict.helpers.o" "$upstream/verdict/helpers.c"
"${rattle[@]}" bodies "${args[@]}" --crate-name verdict --output "$out/verdict.rtb" \
    "$upstream/verdict/src/main.rt"
"$driver" --whole -o "$out/verdict" "$out/verdict.rtb" "${bodies[@]}" "$out/verdict.helpers.o" \
    "$out/libverdict_shims.a"
: > "$out/verdict.expected"
echo 0 > "$out/verdict.status"
cp "$tests/run-diff.sh" "$out/"
