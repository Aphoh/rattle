#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
set -eu

if [ "$#" -ne 1 ]; then
    echo "usage: sh $0 ADD_ELF" >&2
    exit 2
fi

verify=$(CDPATH='' cd "$(dirname "$0")" && pwd)
python3 -B "$verify/bind-add.py" "$1"
python3 -B "$verify/image-antt.py" "$1" --check "$verify/../proofs/src/AddImage.antt"

cache=$(mktemp -d)
trap 'rm -rf "$cache"' EXIT
ANTT_CACHE_DIR="$cache/arm64"
export ANTT_CACHE_DIR
cd "$verify/../proofs"
antt check -j 4 src
antt-core --kernel both -j 4 --allow-native-ext nat \
    --show AArch64.Proofs.Add.add_returns --show Arm64.AddProcess.add_process "$ANTT_CACHE_DIR"

cd mir
ANTT_CACHE_DIR="$cache/mir"
antt check -j 4 src
antt-core --kernel both -j 4 --allow-native-ext nat,char,string \
    --show Arm64Mir.add_agrees "$ANTT_CACHE_DIR"
