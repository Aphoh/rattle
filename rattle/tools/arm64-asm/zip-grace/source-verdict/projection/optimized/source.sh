#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
tree=$(cd "$1" && pwd -P)
bundle=$(cd "$2" && pwd -P)
work=$3
(cd "$here" && sha256sum --quiet -c SHA256SUMS)
(cd "$bundle" && sha256sum --quiet -c SHA256SUMS)
(cd "$tree/rattle/tools/arm64-asm/proofs" && sha256sum --quiet -c "$bundle/receipts/inputs.sha256")
mkdir "$work"
cd "$work"
work=$PWD
mkdir tmp base extension src
export TMPDIR=$work/tmp ANTT_CACHE_DIR=$work/cache ANTT_JOBS=${ANTT_JOBS:-3} PYTHONDONTWRITEBYTECODE=1
ulimit -s "$(ulimit -Hs)"
(cd base
 python3 -B "$bundle/generator/select.py" "$tree" >selection.log
 python3 -B "$bundle/generator/add.py"
 python3 -B "$bundle/generator/bridge.py" "$tree"
 cmp "$bundle/base/Lib.antt" src/Lib.antt)
(cd extension
 python3 -B "$bundle/generator/next.py" "$tree" "$work/base" >issued.log
 cmp "$bundle/extension/Lib.antt" src/Lib.antt
 cmp "$bundle/extension/missing.tsv" missing.tsv)
python3 -B - <<'PY'
import json
from pathlib import Path
project=json.loads(Path('extension/antt-project.json').read_text())
project['mounts']['SliceExtensions']=str(Path('extension').resolve())
project['name']='TableInlining'
Path('antt-project.json').write_text(json.dumps(project,indent=2)+'\n')
PY
cp "$bundle/generator/issuer.py" .
cp "$here/generator/"* .
python3 -B inline.py "$tree" 0x24ef6f9b11240ea6
cmp "$here/Lib.antt" src/Lib.antt
awk -F'\t' '$1!="24ef6f9b11240ea6"' extension/missing.tsv >missing.tsv
cmp "$here/missing.tsv" missing.tsv
"${ANTT:-antt}" check . >elaborate.raw 2>&1
args=()
while IFS= read -r root; do args+=(--show "$root"); done <"$here/slice-roots.txt"
"${EXPORT_CLOSURE:-export-closure}" -j "$ANTT_JOBS" --allow-native-ext nat,char,string "${args[@]}" --export-closure slice cache
"${ANTT_CORE:-antt-core}" --kernel both --hashes --step-limit 500000000 -j "$ANTT_JOBS" --allow-native-ext nat,char,string "${args[@]}" slice >slice.raw 2>&1
python3 -B "$here/audit.py" slice.raw slice
sha256sum slice.raw
mkdir -p mutation/src
cp antt-project.json mutation/
python3 -B - <<'PY'
from pathlib import Path
s=Path('src/Lib.antt').read_text()
needle='(M.constant (M.int M.u16) 511)'
assert s.count(needle)==2
Path('mutation/src/Lib.antt').write_text(s.replace(needle,needle.replace('511','510'),1))
PY
cd mutation
if "${ANTT:-antt}" check . >mutation.raw 2>&1; then
    echo 'Incorrect helper constant was accepted' >&2
    exit 1
fi
grep -E 'TypeMismatch: in .(inline_copies|finish_check)' mutation.raw | cut -c1-180
echo 'The source checker rejected the changed intermediate sentinel.'
