#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Standalone build using the same crate labels as Bazel and the bootstrap.
set -euo pipefail
cd "$(dirname "$0")/../.."
source bootstrap/steps.sh
export PATH="$PWD/build:$PATH"

# codegen::split_limits pulls in the host compiler's generated instruction table.
listings=compiler/backend/abi/tables/listings
if [[ ! -s build/$listings/src/lib.rt ]]; then
    mkdir -p "build/$listings/src"
    table=$(mktemp "build/$listings/src/table.XXXXXX")
    trap 'rm -f -- "$table"' EXIT
    {
        cat "$listings/line.rt"
        antt nf --whole --no-cache compiler/backend/abi/tables/assembly/src/Print.antt text | tr -d '"'
    } > "$table"
    mv "$table" "build/$listings/src/lib.rt"
fi

inputs=()
for label in $(crates tools/arm64-asm:arm64_asm); do
    input="$(name "$label")=$(root "$label")"
    for dep in $(dependencies "$label"); do
        input+=",$(name "$dep")"
    done
    inputs+=("$input")
done
rattle build --unproved --crate-name arm64_asm --output build/arm64_asm \
    --library-crates core,os,access,heap,global,alloc,std "${inputs[@]}"
