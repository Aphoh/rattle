#!/bin/bash
# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0

# check.sh: checks the proof that both processors share, and the theorem about executables for AArch64.
# It needs `antt` on PATH, Bash 4 and GNU tools. It uses build/, as Bazel does not know these files yet.

set -euo pipefail
cd "$(dirname "$0")/../../.."
bootstrap/mounts/generate.sh
export ANTT_CACHE_DIR=${ANTT_CACHE_DIR:-$PWD/build/arm64-cache}
mkdir -p "$ANTT_CACHE_DIR"
ulimit -s "$(ulimit -Hs)"

# check FOLDER FILE. For a library, FILE is `src`: `Lib.antt` alone leaves out the modules that it names.
check() {
  local log
  log=$(mktemp)
  local advice=(--no-advice)
  [ -d "$1/$2" ] && advice=()
  if (cd "$1" && antt check "${advice[@]}" "$2") > "$log" 2>&1; then
    echo "PASS $1/$2"
  else
    grep -v 'note: ' "$log" | head -40
    echo "FAIL $1/$2"
    return 1
  fi
}

# Both processors share these files, so they go first and fill the cache.
check build/mounts/runtime_theory src/specs/Lemmas/Theorem.antt
bootstrap/isa/a64/generate.sh
# One log per check, in parallel: the float arithmetic, the chip, its Linux, and the end theorem of the small backend for each processor.
pids=()
for at in compiler/backend/arm64/floats:src compiler/backend/arm64/chip:src compiler/backend/arm64/linux:src/Executable.antt \
  build/a64/proof:src/Meets.antt bootstrap/proof:src/Meets.antt; do
  check "${at%%:*}" "${at#*:}" &
  pids+=($!)
done
failed=0
for pid in "${pids[@]}"; do wait "$pid" || failed=1; done
exit $failed
