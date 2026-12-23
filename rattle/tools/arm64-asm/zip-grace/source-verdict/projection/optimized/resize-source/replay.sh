#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
mode=$1
proof=$2
dest=$3
case "$mode:$proof:$#" in
    stock:slice:3|stock:full:3|source:slice:4|source:full:4) ;;
    *) echo 'usage: replay.sh stock [slice|full] OUT | replay.sh source [slice|full] OUT PREPARED_SOURCE' >&2; exit 2 ;;
esac
if [[ $mode == source ]]; then
    prepared=$(cd "$4" && pwd -P)
fi
(cd "$here" && sha256sum --quiet -c SHA256SUMS)
mkdir "$dest"
cd "$dest"
work=$PWD
ulimit -s "$(ulimit -Hs)"
jobs=${ANTT_JOBS:-4}
args=()
while IFS= read -r name; do args+=(--show "$name"); done <"$here/reference/$proof-roots.txt"
if [[ $mode == stock ]]; then
    tar xzf "$here/$proof-closure.tgz"
    sha256sum --quiet -c closure.SHA256SUMS
else
    export PREPARED_SOURCE="$prepared"
    if [[ $proof == full ]]; then
        cp -a "$prepared" source
        PREPARED_SOURCE="$work/source"
        patch_file="$here/source/shared-optimizer-transport.patch"
        (
            cd "$PREPARED_SOURCE"
            if patch --dry-run --reverse --force --fuzz=0 -p1 <"$patch_file" >"$work/transport-patch-reverse.log"; then
                echo 'Prepared source already has optimizer transport'
            else
                patch --batch --forward --fuzz=0 -p1 <"$patch_file" >"$work/transport-patch.log"
            fi
        )
    fi
    (cd "$PREPARED_SOURCE/rattle/tools/arm64-asm/proofs" && sha256sum --quiet -c "$here/reference/inputs.sha256")
    mkdir base extension table resize
    cd "$work/base"
    python3 -B "$here/generator/select.py" "$PREPARED_SOURCE" >selection.log
    python3 -B "$here/generator/add.py"
    python3 -B "$here/generator/bridge.py" "$PREPARED_SOURCE"
    cmp "$here/reference/base.antt" src/Lib.antt
    cd "$work/extension"
    python3 -B "$here/generator/next.py" "$PREPARED_SOURCE" "$work/base" >issued.log
    cmp "$here/reference/extension.antt" src/Lib.antt
    cd "$work"
    mkdir table/src resize/src
    case "$proof" in
      slice) cp "$here/source/TableSlice.antt" table/src/Lib.antt ;;
      full) cp "$here/source/TableTransport.antt" table/src/Lib.antt ;;
    esac
    python3 -B "$here/generator/resize-rule.py" "$here/reference/fresh.tsv" "$here/generator/Resize.template" resize/src/Lib.antt >candidate.log
    cmp "$here/source/ResizeSlice.antt" resize/src/Lib.antt
    if [[ $proof == full ]]; then
        python3 - "$here" <<'PY'
from pathlib import Path
import sys
here=Path(sys.argv[1])
p=Path('resize/src/Lib.antt')
p.write_text((here/'source/transport-imports.antt').read_text()+p.read_text()+(here/'source/transport-lemma.antt').read_text())
PY
        cmp "$here/source/ResizeTransport.antt" resize/src/Lib.antt
    fi
    python3 - <<'PY'
import json
from pathlib import Path
def put(name,obj):
    Path(f'{name}/antt-project.json').write_text(json.dumps(obj,indent=2))
obj=json.loads(Path('base/antt-project.json').read_text())
obj['name']='TableInlining'
obj['mounts']['OptimizerSlice']=str(Path('base').resolve())
obj['mounts']['SliceExtensions']=str(Path('extension').resolve())
put('table',obj)
obj['name']='ZipResizeWrapper'
obj['mounts']['TableInlining']=str(Path('table').resolve())
put('resize',obj)
PY
    export ANTT_CACHE_DIR="$work/cache"
    mkdir "$ANTT_CACHE_DIR"
    cd "$work/resize"
    "${ANTT:-antt}" check -j "$jobs" . >"$work/source.raw" 2>&1
    cd "$work"
    "${EXPORT_CLOSURE:-export-closure}" -j "$jobs" --allow-native-ext nat,char,string "${args[@]}" --export-closure final-objects "$ANTT_CACHE_DIR" >export.raw 2>&1
fi
"${ANTT_CORE:-antt-core}" --kernel both --hashes --step-limit 500000000 -j "$jobs" --allow-native-ext nat,char,string "${args[@]}" final-objects >stock.raw 2>&1
python3 -B "$here/generator/audit.py" "$here/reference/$proof-roots.txt" "$(cat "$here/reference/$proof.count")" stock.raw >receipt.txt
cmp "$here/receipts/$proof-canonical.txt" receipt.txt
cat receipt.txt
