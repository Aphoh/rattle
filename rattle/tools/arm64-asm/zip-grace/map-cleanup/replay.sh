#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
test "$#" = 1
base=$(realpath "$1")
bundle=$(cd "$(dirname "$0")" && pwd -P)
(cd "$bundle" && sha256sum --quiet -c SHA256SUMS)
work=$(mktemp -d "${TMPDIR:-/tmp}/grace-map-cleanup.XXXXXXXX")
echo "Replay directory $work"
printf '%s  %s\n' \
    9c2ca24ffbbe5eb989eabbe0376ba0306b3c183a3a42028a2b800d2c078f442e "$(command -v antt)" \
    5e2059f622d0d129097d455426b4c3045198d5a91d687968f396a85a327522dd "$(command -v antt-core)" \
    ae3f4ca5119b64e1795cfc9df1c0e716909ca9e52055555e785b924a1333858f "$(command -v export-closure)" | sha256sum -c
cp -a "$base" "$work/source"
mkdir "$work/tmp"
cd "$work/source"
sha256sum --quiet -c "$bundle/before.sha256"
patch --batch --forward --fuzz=0 -p1 < "$bundle/map-cleanup.patch"
sha256sum --quiet -c "$bundle/after.sha256"
ln -sfn "$work/source" zip-growth-copy/proof-base
python3 -B - "$base" "$work/source" <<'PY'
from pathlib import Path
import sys

old, here = sys.argv[1:]
for item in Path(here).rglob('antt-project.json'):
    data = item.read_text()
    if old in data:
        item.write_text(data.replace(old, here))
PY
export ANTT_CACHE_DIR="$work/cache" TMPDIR="$work/tmp" ANTT_JOBS=${ANTT_JOBS:-5}
ulimit -s "$(ulimit -Hs)"
(cd rattle/build/mounts/linux && antt check --no-advice src/SlotWidthAudit.antt) >"$work/x86-source.log" 2>&1
(cd rattle/tools/arm64-asm/proofs/refinement && antt check --no-advice src/SlotCleanupAudit.antt) >"$work/legacy-source.log" 2>&1
(cd rattle/tools/arm64-asm/proofs/zip-checksum-block-check && antt check --no-advice src/FrozenCleanupAudit.antt) >"$work/linked-source.log" 2>&1
args=()
while IFS= read -r root; do args+=(--show "$root"); done <"$bundle/roots.txt"
export-closure -j "$ANTT_JOBS" --allow-native-ext nat,char,string "${args[@]}" --export-closure "$work/objects" "$work/cache"
(cd "$work/objects" && sha256sum --quiet -c "$bundle/objects.sha256")
antt-core --kernel both --hashes --step-limit 500000000 -j "$ANTT_JOBS" --allow-native-ext nat,char,string \
    "${args[@]}" "$work/objects" >"$work/stock.raw" 2>&1
awk 'length($0)<600 && /^(kernel:|checked:|-- it rests on |passed$)/ {print}' "$work/stock.raw"
test "$(grep -c '^-- it rests on .* axioms: none$' "$work/stock.raw")" = 13
sha256sum "$work/stock.raw"
