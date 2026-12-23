#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
mode=$1
dest=$2
case "$mode:$#" in
  stock:2|source:4) ;;
  *) echo 'usage: replay.sh stock OUT | replay.sh source OUT PREPARED_SOURCE PRIOR_10_OF_80_SOURCE_REPLAY' >&2; exit 2 ;;
esac
if [[ $mode == source ]]; then
    PREPARED_SOURCE=$(cd "$3" && pwd -P)
    export PREPARED_SOURCE
    prior=$(cd "$4" && pwd -P)
    (cd "$prior/src" && sha256sum --quiet -c "$here/prior-free-recent.sha256")
fi
(cd "$here" && sha256sum --quiet -c SHA256SUMS)
mkdir "$dest"
cd "$dest"
ulimit -s "$(ulimit -Hs)"
jobs=${ANTT_JOBS:-4}
args=()
while IFS= read -r name; do args+=(--show "$name"); done <"$here/roots.txt"
if [[ $mode == stock ]]; then
    tar xzf "$here/closure.tgz"
    sha256sum --quiet -c closure.SHA256SUMS
else
    mkdir src cache
    cp -R "$here/generator" "$here/extension" .
    export ANTT_CACHE_DIR="$PWD/cache"
    python3 -B - "$prior" <<'PY'
import json,sys
from pathlib import Path
d=json.loads((Path(sys.argv[1])/'antt-project.json').read_text())
assert d['name']=='ZipFreeRecent'
d['name']='ZipShrink'
Path('antt-project.json').write_text(json.dumps(d,indent=2)+'\n')
PY
    python3 -B generator/inline_recent.py 1
    python3 -B generator/inline_recent.py 2
    python3 -B generator/propagate_recent.py
    python3 -B generator/finish_recent.py
    python3 -B generator/inline_recent.py reset
    python3 -B generator/propagate_recent.py reset
    python3 -B generator/finish_recent.py reset
    python3 -B generator/aggregate.py "$prior"
    cp "$here/source/Lib.antt" src/
    python3 -B generator/coverage.py >coverage.tsv
    cmp "$here/coverage.tsv" coverage.tsv
    for file in "$here"/source/*.antt; do cmp "$file" "src/${file##*/}"; done
    "${ANTT:-antt}" check -j "$jobs" . >source.raw 2>&1
    "${EXPORT_CLOSURE:-export-closure}" -j "$jobs" --allow-native-ext nat,char,string "${args[@]}" --export-closure final-objects "$ANTT_CACHE_DIR" >export.raw 2>&1
fi
"${ANTT_CORE:-antt-core}" --kernel both --hashes --step-limit 500000000 -j "$jobs" --allow-native-ext nat,char,string "${args[@]}" final-objects >stock.raw 2>&1
python3 -B "$here/audit.py" "$here/roots.txt" "$(cat "$here/count")" stock.raw >receipt.txt
cmp "$here/receipts/canonical.txt" receipt.txt
cat receipt.txt
