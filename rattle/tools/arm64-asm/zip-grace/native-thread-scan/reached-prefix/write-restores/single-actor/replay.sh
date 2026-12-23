#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
test "$#" = 1
source=$(realpath "$1")
bundle=$(cd "$(dirname "$0")" && pwd -P)
parent=$(cd "$bundle/.." && pwd -P)
(cd "$bundle" && sha256sum --quiet -c SHA256SUMS)
(cd "$parent" && sha256sum --quiet -c SHA256SUMS)
printf '%s  %s\n' \
    9c2ca24ffbbe5eb989eabbe0376ba0306b3c183a3a42028a2b800d2c078f442e "$(command -v antt)" \
    5e2059f622d0d129097d455426b4c3045198d5a91d687968f396a85a327522dd "$(command -v antt-core)" \
    ae3f4ca5119b64e1795cfc9df1c0e716909ca9e52055555e785b924a1333858f "$(command -v export-closure)" | sha256sum -c
work=$(mktemp -d "${TMPDIR:-/tmp}/grace-single-actor.XXXXXXXX")
echo "Replay directory $work"
cd "$work"
cp -R "$parent/src" "$parent/control" .
cp "$bundle/SingleActor.antt" src/
sed -i '1ipub mod SingleActor' src/Lib.antt
mkdir tmp
python3 -B "$parent/prepare.py" "$source"
(cd GraceZipWholeSvc/src && sha256sum --quiet -c "$parent/before.sha256")
(cd GraceZipLinkRegister/src && sha256sum --quiet -c "$parent/link-register.sha256")
patch --fuzz=0 -s GraceZipWholeSvc/src/Safe.antt < "$parent/low32.patch"
(cd GraceZipWholeSvc/src && sha256sum --quiet -c "$parent/after-low32.sha256")
(cd GraceZipWholeSvc/src && patch --batch --fuzz=0 -s -p1 < "$parent/output.patch")
(cd GraceZipWholeSvc/src && sha256sum --quiet -c "$parent/after.sha256")
export ANTT_CACHE_DIR="$work/cache" TMPDIR="$work/tmp" ANTT_JOBS=${ANTT_JOBS:-4}
ulimit -s "$(ulimit -Hs)"
antt check src >source.log 2>&1
args=()
while IFS= read -r root; do args+=(--show "$root"); done <"$bundle/roots.txt"
export-closure -j "$ANTT_JOBS" --allow-native-ext nat,char,string "${args[@]}" --export-closure objects cache
(cd objects && sha256sum --quiet -c "$bundle/objects.sha256")
antt-core --kernel both --hashes --step-limit 500000000 -j "$ANTT_JOBS" --allow-native-ext nat,char,string \
    "${args[@]}" objects >stock.raw 2>&1
awk 'length($0)<600 && /^(kernel:|checked:|-- it rests on |passed$)/ {print}' stock.raw
test "$(grep -c '^-- it rests on .* axioms: none$' stock.raw)" = 3
sha256sum stock.raw
