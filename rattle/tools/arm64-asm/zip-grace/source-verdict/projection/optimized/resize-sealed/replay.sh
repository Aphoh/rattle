#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
prior=$(cd "$1" && pwd -P)
work=$2
(cd "$here" && sha256sum --quiet -c SHA256SUMS)
(cd "$prior/joined" && sha256sum --quiet -c "$here/original-objects.sha256")
printf '%s  %s\n' 8028f056379cba82177726417ddb279ba84a30364419bfe61e37f59fe10da5cf "$prior/optimized.core.antt" | sha256sum -c -
mkdir "$work"
cd "$work"
mkdir joined
cp -a "$prior/joined/." joined/
cp "$here/resize-wrapper.oantt" joined/99999.oantt
cat "$prior/optimized.core.antt" "$here/resize.inc" >extended.core.antt
read -r digest _ < "$here/core.sha256"
printf '%s  %s\n' "$digest" extended.core.antt | sha256sum -c -
ulimit -s "$(ulimit -Hs)"
args=()
while IFS= read -r name; do args+=(--show "$name"); done <"$here/roots.txt"
"${ANTT_CORE:-antt-core}" --kernel both --hashes --step-limit 500000000 -j "${ANTT_JOBS:-5}" --allow-native-ext nat,char,string "${args[@]}" joined extended.core.antt >stock.raw 2>&1
python3 -B "$here/audit.py" "$here" stock.raw >receipt.txt
cmp "$here/receipt.txt" receipt.txt
cat receipt.txt
