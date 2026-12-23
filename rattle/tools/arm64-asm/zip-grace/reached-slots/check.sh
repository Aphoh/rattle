#!/bin/bash
set -euo pipefail
export TMPDIR=$PWD/tmp
export ANTT_CACHE_DIR=$PWD/cache ANTT_JOBS=4
name=$1
trap 's=$?; echo "$s" >"$name.exit"' EXIT
ulimit -s "$(ulimit -Hs)"
"${ANTT:-/scratch/bin/antt}" check . >"$name.raw" 2>&1
