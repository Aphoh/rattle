#!/bin/bash
set -euo pipefail
export TMPDIR="$PWD/tmp"
export ANTT_CACHE_DIR="$PWD/cache" ANTT_JOBS=3
name=$1
trap 's=$?; echo "$s" >"$name.exit"' EXIT
ulimit -s "$(ulimit -Hs)"
"${ANTT:-/scratch/bin/antt}" check --no-advice --step-limit 500000000 src/Lib.antt >"$name.raw" 2>&1
