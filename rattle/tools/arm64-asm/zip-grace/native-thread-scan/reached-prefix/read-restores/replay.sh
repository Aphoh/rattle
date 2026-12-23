#!/usr/bin/env bash
set -euo pipefail
export TMPDIR=$PWD/tmp
ulimit -s "$(ulimit -Hs)"
name=$1
trap 's=$?; echo $s >"$name.exit"' EXIT
args=()
while IFS= read -r root; do args+=(--show "$root"); done <roots.txt
"${EXPORT:-/scratch/zip-proof-recovery-98b1e766/export-closure}" -j 3 --allow-native-ext nat,char,string "${args[@]}" --export-closure "$name-objects" cache
(cd "$name-objects" && find . -name '*.oantt' -print0|LC_ALL=C sort -z|xargs -0 sha256sum) >"$name-objects.sha256"
"${CORE:-/scratch/bin/antt-core}" --kernel both --hashes --step-limit 500000000 -j 3 --allow-native-ext nat,char,string "${args[@]}" "$name-objects" >"$name.raw" 2>&1
grep -E '^(kernel: |checked: |native extensions enabled: |-- content hash of the statement of |-- it rests on |passed$)' "$name.raw"
sha256sum "$name.raw" "$name-objects.sha256" src/Lib.antt
