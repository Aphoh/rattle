#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
prior=$(cd "$1" && pwd -P)
work=$2
(cd "$here" && sha256sum --quiet -c SHA256SUMS)
(cd "$prior/joined" && sha256sum --quiet -c "$here/prior-objects.sha256")
(cd "$prior" && sha256sum --quiet -c "$here/prior-core.sha256")
mkdir "$work"
cd "$work"
mkdir joined
cp -a "$prior/joined/." joined/
cp "$here/tls-destructor.oantt" joined/99998.oantt
cp "$here/propagation.oantt" joined/04577.oantt
cat "$prior/extended.core.antt" "$here/destructor.inc" >extended.core.antt
sha256sum --quiet -c "$here/core.sha256"
ulimit -s "$(ulimit -Hs)"
args=()
while IFS= read -r name; do args+=(--show "$name"); done <"$here/roots.txt"
"${ANTT_CORE:-antt-core}" --kernel both --hashes --step-limit 500000000 -j "${ANTT_JOBS:-5}" --allow-native-ext nat,char,string "${args[@]}" joined extended.core.antt >stock.raw 2>&1
python3 -B "$here/audit.py" "$here" stock.raw >receipt.txt
cmp "$here/receipt.txt" receipt.txt
cat receipt.txt
