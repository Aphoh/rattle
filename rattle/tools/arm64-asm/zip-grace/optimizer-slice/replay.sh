#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
mode=$1
work=$2
[[ "$mode" == stock || "$mode" == base || "$mode" == extension ]] || exit 2
if [[ "$mode" != stock ]]; then
    tree=$(cd "$3" && pwd -P)
    (cd "$tree/rattle/tools/arm64-asm/proofs" && sha256sum --quiet -c "$here/receipts/inputs.sha256")
fi
(cd "$here" && sha256sum --quiet -c SHA256SUMS)
mkdir "$work"
cd "$work"
work=$PWD
mkdir tmp
export TMPDIR=$work/tmp ANTT_CACHE_DIR=$work/cache ANTT_JOBS=${ANTT_JOBS:-3} PYTHONDONTWRITEBYTECODE=1
ulimit -s "$(ulimit -Hs)"
if [[ "$mode" == stock ]]; then
    branch=extension
    (cd "$here" && sha256sum --quiet -c receipts/stock-archive.sha256)
    mkdir objects
    tar -xzf "$here/extended-objects.tar.gz" -C objects
    (cd objects && sha256sum --quiet -c "$here/receipts/extended-objects.sha256")
else
    branch=$mode
    mkdir base
    cd base
    python3 -B "$here/generator/select.py" "$tree" >selection.log
    python3 -B "$here/generator/add.py"
    python3 -B "$here/generator/bridge.py" "$tree"
    cmp "$here/base/slice.tsv" slice.tsv
    cmp "$here/base/missing.tsv" missing.tsv
    cmp "$here/base/Lib.antt" src/Lib.antt
    if [[ "$mode" == extension ]]; then
        mkdir "$work/extension"
        cd "$work/extension"
        python3 -B "$here/generator/next.py" "$tree" "$work/base" >issued.log
        cmp "$here/extension/issued.tsv" issued.tsv
        cmp "$here/extension/missing.tsv" missing.tsv
        cmp "$here/extension/Lib.antt" src/Lib.antt
    fi
    "${ANTT:-antt}" check . >"$work/source.raw" 2>&1
    cd "$work"
fi
args=()
while IFS= read -r root; do args+=(--show "$root"); done <"$here/$branch/roots.txt"
if [[ "$mode" != stock ]]; then
    "${EXPORT_CLOSURE:-export-closure}" -j "$ANTT_JOBS" --allow-native-ext nat,char,string "${args[@]}" --export-closure objects cache
fi
"${ANTT_CORE:-antt-core}" --kernel both --hashes --step-limit 500000000 -j "$ANTT_JOBS" --allow-native-ext nat,char,string "${args[@]}" objects >stock.raw 2>&1
python3 -B "$here/generator/audit.py" "$branch" stock.raw >receipt.txt
cmp "$here/$branch/receipt.txt" receipt.txt
cat receipt.txt
sha256sum stock.raw

