#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# usage: sweep-pack.sh SWEEP_OUT TARBALL_PREFIX [PROGRAMS_PER_TARBALL]
# Packs what `SWEEP_PHASE=build sweep.py` built, with the tests' inputs and
# this script's directory, into tarballs of PROGRAMS_PER_TARBALL programs (default
# 150). On an AArch64 machine, unpack one and run, from its top:
#   SWEEP_OUT=$PWD/out SWEEP_PHASE=run SWEEP_EXEC= python3 rattle/tools/arm64-asm/tests/sweep.py
set -euo pipefail
[[ $# -ge 2 ]] || { sed -n 2,7p "$0" >&2; exit 2; }
out=$(realpath "$1") prefix=$2 per=${3:-150}
here=$(cd "$(dirname "$0")" && pwd)
rattle=$(cd "$here/../../.." && pwd)
mapfile -t built < <(cd "$out" && grep -l '"phase": "built"' -- *.json | sed 's/\.json$//')
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
for ((i = 0; i < ${#built[@]}; i += per)); do
    rm -rf "${stage:?}"/*
    mkdir -p "$stage/rattle/tools/arm64-asm" "$stage/out"
    cp -r "$rattle/tests" "$stage/rattle/"
    cp -r "$here" "$stage/rattle/tools/arm64-asm/"
    for name in "${built[@]:i:per}"; do
        mkdir -p "$stage/out/$name"
        cp "$out/$name.json" "$stage/out/"
        cp "$out/$name/prog" "$out/$name"/gen_* "$stage/out/$name/" 2>/dev/null || true
    done
    tar czf "$prefix.$((i / per)).tar.gz" -C "$stage" rattle out
    echo "$prefix.$((i / per)).tar.gz"
done
