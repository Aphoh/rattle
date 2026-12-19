#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Build the example programs for AArch64, against the standard library in
# LIBRARY_ARTIFACT_DIR, and for x86-64 natively, whose output and status are
# the expected ones. Copy OUTPUT_DIR to AArch64 Linux and run run-diff.sh
# there. zlib.sh builds the zlib examples. The ray tracer's demo and claim
# are left out, since its fast kernel is written in AVX2.
set -euo pipefail
export LC_ALL=C

if [[ $# != 2 ]]; then
    echo "usage: $0 LIBRARY_ARTIFACT_DIR OUTPUT_DIR" >&2
    exit 2
fi
library=$(cd "$1" && pwd)
mkdir -p "$2"
out=$(cd "$2" && pwd)
tests=$(cd "$(dirname "$0")" && pwd)
cd "$tests/../../.."
source bootstrap/steps.sh
# A crate's logic libraries are in its build file too, but have no root.
eval "all_$(declare -f dependencies)"
dependencies() {
    local dep
    for dep in $(all_dependencies "$1"); do
        [[ -z $(root "$dep") ]] || echo "$dep"
    done
}
host=${RATTLE:-$PWD/build/rattle}
export RATTLE=$host
rattle=$tests/rattle-aarch64

declare -A built
# compile_crate FOLDER CRATE. The library's crates are already built.
compile_crate() {
    local folder=$1 crate=$2 dep
    if [[ $crate == library/* || -n ${built[$crate]:-} ]]; then return; fi
    built[$crate]=1
    for dep in $(dependencies "$crate"); do
        compile_crate "$folder" "$dep"
    done
    source_step "$rattle" "$folder" "$crate" interface
    source_step "$rattle" "$folder" "$crate" codegen-interface
    source_step "$rattle" "$folder" "$crate" bodies
    mv "$folder/$(name "$crate").bodies" "$folder/$(name "$crate").rtb"
}

# NAME CRATE [STDIN]
example() {
    local name=$1 crate=$2 folder=$out/$1.build c dep input sources=() bodies=() status
    echo "Building $name"
    mkdir -p "$folder"
    for c in "$library"/*.{interface,codegen-interface,rtb}; do
        ln -sf "$c" "$folder/"
    done
    built=()
    compile_crate "$folder" "$crate"
    for c in $(crates "$crate"); do
        input="$(name "$c")=$(root "$c")"
        for dep in $(dependencies "$c"); do
            input+=",$(name "$dep")"
        done
        sources+=("$input")
        [[ $c == "$crate" ]] || bodies+=("$folder/$(name "$c").rtb")
    done
    "$tests/../arm64" --whole -o "$out/$name" "$folder/$(name "$crate").rtb" "${bodies[@]}"
    "$host" build --unproved --crate-name "$(name "$crate")" --output "$folder/amd64" \
        --library-crates core,os,access,heap,global,alloc,std "${sources[@]}"
    local stdin=/dev/null
    if [[ -n ${3:-} ]]; then
        stdin=$out/$name.stdin
        echo "$3" > "$stdin"
    fi
    set +e
    "$folder/amd64" < "$stdin" > "$out/$name.expected"
    status=$?
    set -e
    echo "$status" > "$out/$name.status"
}

example chunks examples/chunks/tests
example rounding examples/rounding/tests
example ray_tracer examples/ray_tracer/tests
example exprc examples/exprc/cli '1 2 add 7 mul neg'
# The expression compiler writes an x86-64 program, which runs here.
cp /usr/bin/true "$out/exprc.program"
cat "$out/exprc.expected" > "$out/exprc.program"
[[ $("$out/exprc.program") == -21 ]]
cp "$tests/run-diff.sh" "$out/"
