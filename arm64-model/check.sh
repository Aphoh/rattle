#!/bin/sh
# SPDX-License-Identifier: Apache-2.0

# check.sh: checks the model, its proofs and its tests, then checks the result again with both kernels.
# It needs `antt` and `antt-core` on PATH, Bash 4.4 and GNU tools.
set -eu
cd "$(CDPATH='' cd "$(dirname "$0")" && pwd)"
# The model imports the pinned model of x86. This writes it to rattle/build from its lock file.
../rattle/bootstrap/mounts/generate.sh
cd antt
cache=$(mktemp -d)
trap 'rm -rf "$cache"' EXIT
ANTT_CACHE_DIR=$cache
export ANTT_CACHE_DIR
antt check -j "${JOBS:-4}" AArch64
antt-core --kernel both -j "${JOBS:-4}" --allow-native-ext nat "$ANTT_CACHE_DIR"
