#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Compare output on Grace with Rattle's optimizing AMD64 backend.
# Use only test archives produced by zlib-interop.py and zlib-run.sh.
set -euo pipefail
if [[ $# != 3 ]]; then
    echo "usage: $0 BUILD_DIR CASES.tar.gz STREAMS.tar.gz" >&2
    exit 2
fi
[[ $(uname -m) == x86_64 ]]
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
tar xzf "$2" -C "$work"
tar xzf "$3" -C "$work"
"$1/round_trip.amd64" 'Rattle zlib on AArch64'
"$1/round_trip.amd64" ''
count=0
for input in "$work"/cases/*.raw; do
    name=${input##*/}
    name=${name%.raw}
    for level in {0..10}; do
        stream=$work/streams/$name.$level.z
        "$1/compress.amd64" "$level" < "$input" > "$work/out"
        cmp "$stream" "$work/out"
        "$1/decompress.amd64" < "$stream" > "$work/back"
        cmp "$input" "$work/back"
        count=$((count + 1))
    done
done
echo "$count native ARM64 streams matched Rattle AMD64 byte for byte and decoded on AMD64"
