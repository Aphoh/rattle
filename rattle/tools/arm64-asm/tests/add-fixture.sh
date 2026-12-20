#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Generate the wrapping-add fixture using library artifacts from bodies.sh.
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
prefix=${CROSS_COMPILE-aarch64-linux-gnu-}

mkdir -p "$out"
args=(--library-crates core,os,access,heap,global,alloc,std)
for dep in core std; do
    args+=(--interface "$library/$dep.interface" --codegen-interface "$library/$dep.codegen-interface")
done

cp "$tests/add.rt" "$out/add.rt"
"$rattle" bodies "${args[@]}" --crate-name add --output "$out/add.rtb" "$out/add.rt"
inputs=("$out/add.rtb" "$library"/{core,os,access,heap,global,alloc,std}.rtb)
"$driver" --whole -S -o "$out/add.s" "${inputs[@]}"
"$driver" --whole -o "$out/add.elf" "${inputs[@]}"
"${prefix}objdump" -d "$out/add.elf" > "$out/add.dis"
"${prefix}readelf" -W -h -l -s -r "$out/add.elf" > "$out/add.layout"
sha256sum "${inputs[@]}" "$out"/add.{rt,s,elf} > "$out/SHA256SUMS"
