#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
mode=$1
dest=$2
case "$mode:$#" in
    stock:2|source:3) ;;
    *) echo 'usage: replay.sh stock OUT | replay.sh source OUT PREVIOUS_8_OF_80_SOURCE_REPLAY' >&2; exit 2 ;;
esac
if [[ $mode == source ]]; then
    previous=$(cd "$3" && pwd -P)
    export PREPARED_SOURCE="$previous/source"
    (cd "$previous/resize/src" && sha256sum --quiet -c "$here/prior-resize.sha256")
fi
(cd "$here" && sha256sum --quiet -c SHA256SUMS)
mkdir "$dest"
cd "$dest"
work=$PWD
ulimit -s "$(ulimit -Hs)"
jobs=${ANTT_JOBS:-4}
args=()
while IFS= read -r name; do args+=(--show "$name"); done <"$here/roots.txt"
if [[ $mode == stock ]]; then
    tar xzf "$here/closure.tgz"
    sha256sum --quiet -c closure.SHA256SUMS
else
    mkdir src cache
    python3 -B "$here/generator/destructor.py" 0x5109202a825b3ef6 "$here/generator/Destructor.template" src/Lib.antt >generated.log
    cmp "$here/source/Lib.antt" src/Lib.antt
    python3 - "$previous/resize" <<'PY'
import json,sys
from pathlib import Path
p=Path(sys.argv[1]).resolve()
d=json.loads((p/'antt-project.json').read_text())
assert d['name']=='ZipResizeWrapper'
d['mounts']['ZipResizeWrapper']=str(p)
d['name']='ZipTlsDestructor'
Path('antt-project.json').write_text(json.dumps(d,indent=2)+'\n')
PY
    export ANTT_CACHE_DIR="$work/cache"
    "${ANTT:-antt}" check -j "$jobs" . >source.raw 2>&1
    "${EXPORT_CLOSURE:-export-closure}" -j "$jobs" --allow-native-ext nat,char,string "${args[@]}" --export-closure final-objects "$ANTT_CACHE_DIR" >export.raw 2>&1
fi
"${ANTT_CORE:-antt-core}" --kernel both --hashes --step-limit 500000000 -j "$jobs" --allow-native-ext nat,char,string "${args[@]}" final-objects >stock.raw 2>&1
python3 -B "$here/audit.py" "$here/roots.txt" 20711 stock.raw >receipt.txt
cmp "$here/receipts/canonical.txt" receipt.txt
cat receipt.txt
