#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
(cd "$here" && sha256sum --quiet -c SHA256SUMS)
cd "$1"
cmp src/Lib.antt "$here/Lib.antt"
mkdir generic
cd generic
mkdir tmp
export TMPDIR=$PWD/tmp ANTT_CACHE_DIR=$PWD/cache ANTT_JOBS=${ANTT_JOBS:-3} PYTHONDONTWRITEBYTECODE=1
ulimit -s "$(ulimit -Hs)"
python3 -B "$here/generic/derive.py"
cmp src/Lib.antt "$here/generic/Lib.antt"
"${ANTT:-antt}" check . >source.raw 2>&1
args=()
while IFS= read -r root; do args+=(--show "$root"); done <"$here/generic/roots.txt"
"${EXPORT_CLOSURE:-export-closure}" -j "$ANTT_JOBS" --allow-native-ext nat,char,string "${args[@]}" --export-closure objects cache
"${ANTT_CORE:-antt-core}" --kernel both --hashes --step-limit 500000000 -j "$ANTT_JOBS" --allow-native-ext nat,char,string "${args[@]}" objects >generic.raw 2>&1
grep -E '^(kernel: |checked: |native extensions enabled: |-- content hash of the statement of |-- it rests on |passed$)' generic.raw >verified.log
cmp "$here/generic/verified.log" verified.log
cat verified.log
sha256sum generic.raw
