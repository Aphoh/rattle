#!/bin/sh
set -eu
cd "$(CDPATH='' cd "$(dirname "$0")" && pwd)/antt"
cache=$(mktemp -d)
trap 'rm -rf "$cache"' EXIT
ANTT_CACHE_DIR=$cache
export ANTT_CACHE_DIR
antt check -j "${JOBS:-4}" AArch64
antt-core --kernel both -j "${JOBS:-4}" --allow-native-ext nat "$ANTT_CACHE_DIR"
