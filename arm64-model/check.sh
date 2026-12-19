#!/bin/sh
set -eu
if [ "$#" -gt 1 ]; then
    echo "usage: sh $0 [ADD_ELF]" >&2
    exit 2
fi
if [ "$#" -eq 1 ]; then
    python3 -B "$(dirname "$0")/../rattle/tools/arm64-asm/verify/bind-add.py" "$1"
fi
cd "$(CDPATH='' cd "$(dirname "$0")" && pwd)/antt"
cache=$(mktemp -d)
trap 'rm -rf "$cache"' EXIT
ANTT_CACHE_DIR=$cache
export ANTT_CACHE_DIR
antt check -j 4 AArch64
antt-core --kernel both -j 4 --allow-native-ext nat "$ANTT_CACHE_DIR"
