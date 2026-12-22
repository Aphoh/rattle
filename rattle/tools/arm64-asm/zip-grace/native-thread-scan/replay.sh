#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
test "$#" = 2
source=$(realpath "$1")
elf=$(realpath "$2")
bundle=$(cd "$(dirname "$0")" && pwd -P)
(cd "$bundle" && sha256sum --quiet -c SHA256SUMS)
printf '%s  %s\n' \
    3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866 "$elf" \
    9c2ca24ffbbe5eb989eabbe0376ba0306b3c183a3a42028a2b800d2c078f442e "$(command -v antt)" \
    5e2059f622d0d129097d455426b4c3045198d5a91d687968f396a85a327522dd "$(command -v antt-core)" \
    ae3f4ca5119b64e1795cfc9df1c0e716909ca9e52055555e785b924a1333858f "$(command -v export-closure)" | sha256sum -c
work=$(mktemp -d "${TMPDIR:-/tmp}/grace-text-scan.XXXXXXXX")
echo "Replay directory $work"
python3 -B "$bundle/../pack-elf.py" "$elf" >"$work/Raw.antt"
cmp "$work/Raw.antt" "$source/elf-raw/src/Raw.antt"
mkdir "$work/project" "$work/tmp"
cp -R "$bundle/src" "$work/project/"
python3 -B - "$bundle" "$source" "$work/project" <<'PY'
import json
from pathlib import Path
import sys

bundle, source, work = [Path(p) for p in sys.argv[1:]]
project = json.loads((bundle / 'antt-project.json').read_text())
prefix = '../../source/'
assert all(s.startswith(prefix) for s in project['mounts'].values())
project['mounts'] = {k: str(source / s.removeprefix(prefix)) for k,s in project['mounts'].items()}
(work / 'antt-project.json').write_text(json.dumps(project))
PY
cd "$work/project"
export ANTT_CACHE_DIR="$work/cache" TMPDIR="$work/tmp" ANTT_JOBS=${ANTT_JOBS:-4}
ulimit -s "$(ulimit -Hs)"
antt check src/Lib.antt >"$work/source.log" 2>&1
args=()
while IFS= read -r root; do args+=(--show "$root"); done <"$bundle/roots.txt"
export-closure -j "$ANTT_JOBS" --allow-native-ext nat,char,string "${args[@]}" --export-closure "$work/objects" "$work/cache"
(cd "$work/objects" && sha256sum --quiet -c "$bundle/objects.sha256")
antt-core --kernel both --hashes --step-limit 500000000 -j "$ANTT_JOBS" --allow-native-ext nat,char,string \
    "${args[@]}" "$work/objects" >"$work/stock.raw" 2>&1
awk 'length($0)<600 && /^(kernel:|checked:|-- it rests on |passed$)/ {print}' "$work/stock.raw"
test "$(grep -c '^-- it rests on .* axioms: none$' "$work/stock.raw")" = 11
sha256sum "$work/stock.raw"
