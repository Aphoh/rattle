#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# check.sh: checks the theorem of the small backend for AArch64, which Bazel does not check. Bazel has no target
# for the proof of the small backend, for either processor. `reference/check.sh` checks it for x86-64, and runs
# this file for AArch64. Bazel checks the other proofs for AArch64, with `bazel test //compiler:proved`.
# It needs `antt` on PATH or in ANTT, Bash 4 and GNU tools.

set -euo pipefail
cd "$(dirname "$0")/../../.."
if [ -z "${IN_JAIL:-}" ]; then  # a jail gets them made
  bootstrap/mounts/generate.sh
  bootstrap/isa/a64/generate.sh
fi
export ANTT_CACHE_DIR=${ANTT_CACHE_DIR:-$PWD/build/arm64-cache}
mkdir -p "$ANTT_CACHE_DIR"
ulimit -s "$(ulimit -Hs)"
"${ANTT:-antt}" check build/a64/proof
