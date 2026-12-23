#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
test "$#" = 2
base=$(realpath "$1")
elf=$(realpath "$2")
bundle=$(cd "$(dirname "$0")" && pwd -P)
(cd "$bundle" && sha256sum --quiet -c SHA256SUMS)
(cd "$base" && sha256sum --quiet -c "$bundle/input.sha256")
work=$(mktemp -d "${TMPDIR:-/tmp}/grace-map-retry.XXXXXXXX")
echo "Replay directory $work"
printf '%s  %s\n' \
    3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866 "$elf" \
    9c2ca24ffbbe5eb989eabbe0376ba0306b3c183a3a42028a2b800d2c078f442e "$(command -v antt)" \
    5e2059f622d0d129097d455426b4c3045198d5a91d687968f396a85a327522dd "$(command -v antt-core)" \
    ae3f4ca5119b64e1795cfc9df1c0e716909ca9e52055555e785b924a1333858f "$(command -v export-closure)" | sha256sum -c
python3 -B "$bundle/../../pack-elf.py" "$elf" >"$work/Raw.antt"
cmp "$work/Raw.antt" "$base/source/elf-raw/src/Raw.antt"
cd "$work"
mkdir tmp retry
for folder in source refusal-entry transport proof; do
    if [[ "$(stat -c %d "$base/$folder")" == "$(stat -c %d "$work")" ]]; then
        cp -al "$base/$folder" .
    else
        cp -a "$base/$folder" .
    fi
done
patch -p1 --fuzz=0 <"$bundle/contexts.patch"
ln -sfn "$work/source" source/zip-growth-copy/proof-base
cp -R "$bundle/src" retry/
python3 -B - "$bundle" "$base" <<'PY'
from pathlib import Path
import json,sys
bundle, base = [Path(p) for p in sys.argv[1:]]
work = Path.cwd()
for path in Path('.').rglob('antt-project.json'):
    text = path.read_text()
    updated = text.replace(str(base)+'/',str(work)+'/')
    if path == Path('source/zip-growth-copy/antt-project.json'):
        prefix = json.loads(updated)
        prefix['mounts'] = {
            key: (value.replace(str(Path('source/zip-growth-copy/proof-base').resolve())+'/',str(work/'source')+'/')
                  if isinstance(value,str) else value) for key,value in prefix['mounts'].items()
        }
        updated = json.dumps(prefix,indent=2)+'\n'
    if updated != text:
        tmp = path.with_suffix('.json.tmp')
        tmp.write_text(updated)
        tmp.replace(path)
p=json.loads((bundle/'antt-project.json').read_text())
p['mounts']={k:str(work/v) for k,v in p['mounts'].items()}
Path('retry/antt-project.json').write_text(json.dumps(p,indent=2)+'\n')
PY
export ANTT_CACHE_DIR="$work/cache" TMPDIR="$work/tmp" ANTT_JOBS=${ANTT_JOBS:-4}
ulimit -s "$(ulimit -Hs)"
(cd retry && antt check src) >source.log 2>&1
args=()
while IFS= read -r root; do args+=(--show "$root"); done <"$bundle/roots.txt"
export-closure -j "$ANTT_JOBS" --allow-native-ext nat,char,string "${args[@]}" --export-closure objects cache
(cd objects && sha256sum --quiet -c "$bundle/objects.sha256")
antt-core --kernel both --hashes --step-limit 500000000 -j "$ANTT_JOBS" --allow-native-ext nat,char,string \
    "${args[@]}" objects >stock.raw 2>&1
awk 'length($0)<600 && /^(kernel:|checked:|-- content hash of the statement of |-- it rests on |passed$)/ {print}' stock.raw
test "$(grep -c '^-- it rests on .* axioms: none$' stock.raw)" = "$(wc -l <"$bundle/roots.txt")"
diff -u <(grep '^-- content hash of the statement of ' "$bundle/retry-stock.log") \
    <(grep '^-- content hash of the statement of ' stock.raw)
