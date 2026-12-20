#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
set -eu

if [ "$#" -ne 2 ]; then
    echo "Usage: sh $0 PR30_SOURCE_DIRECTORY DECOMPRESS_ELF" >&2
    exit 2
fi

here=$(CDPATH='' cd "$(dirname "$0")" && pwd)
source=$(CDPATH='' cd "$1" && pwd)
elf=$(realpath "$2")
expected=3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866
printf '%s  %s\n' "$expected" "$elf" | sha256sum --check --status
(
    cd "$here/fixture"
    sha256sum --check <<'SUMS'
08b95392a26a450f40f5c6f2f34880722a06570ad5d06d1a69766240ecd708b2  decompress.mir.gz
7ccd285c4d801e8a1c76676160c46b4e6584fc604e8e8013c32b9a4085b7845e  function-map.tsv
SUMS
)

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
ln -s "$source" "$work/proof-base"
mkdir "$work/fixture"
ln -s "$elf" "$work/fixture/decompress"
cp "$here/fixture/"* "$work/fixture/"
cp -R "$here/../elf-raw" "$work/elf"
sed -i 's@"../@"../proof-base/@g' "$work/elf/antt-project.json"
python3 -B "$here/../pack-elf.py" "$elf" > "$work/elf/src/Raw.antt"
cp -R "$here/projects" "$work/cpu-proof"
cd "$work/cpu-proof"
mv access/abi abi
mv pad/proof proof
patch --batch --forward --fuzz=0 -p0 < access/rights.patch
patch --batch --forward --fuzz=0 -p0 < pad/snapshot.patch
patch --batch --forward --fuzz=0 -p0 < multi/sequence.patch
patch --batch --forward --fuzz=0 -p0 < unit/exact.patch

python3 -B lowering/check-sites.py --verify "$source/rattle/tools/arm64-asm/verify" "$elf" "$work/fixture/decompress.mir.gz"
python3 -B leaf/check-leaf.py "$work/fixture"
python3 -B repeat/check-repeat.py "$work/fixture" "$source/rattle/examples/zlib"
python3 -B mir26/quote.py "$work/fixture/decompress.mir.gz"
python3 -B caller/quote.py "$work/fixture/decompress.mir.gz"
python3 -B dispatch/quote.py "$work/fixture/decompress.mir.gz"
python3 -B far-loop/quote.py "$work/fixture/decompress.mir.gz"
python3 -B distance/quote.py "$work/fixture/decompress.mir.gz"
python3 -B length/quote.py "$work/fixture/decompress.mir.gz"
python3 -B hit/quote.py "$work/fixture/decompress.mir.gz"
python3 -B root/quote.py "$work/fixture/decompress.mir.gz"
python3 -B guards/quote.py "$work/fixture/decompress.mir.gz"
python3 -B literal/quote.py "$work/fixture/decompress.mir.gz"
python3 -B consume/quote.py "$work/fixture/decompress.mir.gz"

python3 -B main-hit/quote.py "$work/fixture/decompress.mir.gz"

mv lowering check-lowering
mv bindings check-bindings
sed -i -e 's@"../../../../../arm64-model/@"../../proof-base/arm64-model/@g' \
    -e 's@"../../../../compiler/@"../../proof-base/rattle/compiler/@g' \
    -e 's@"../../../../antt/@"../../proof-base/rattle/antt/@g' \
    -e 's@"../../../../logic/@"../../proof-base/rattle/logic/@g' \
    -e 's@"../mir"@"../../proof-base/rattle/tools/arm64-asm/proofs/mir"@' \
    check-lowering/antt-project.json
sed -i 's@"../lowering"@"../check-lowering"@' check-bindings/antt-project.json

if [ ! -d "$source/rattle/build/mounts/base" ]; then
    (cd "$source" && bash rattle/bootstrap/mounts/generate.sh)
fi

ANTT_CACHE_DIR="$work/cache"
export ANTT_CACHE_DIR
for project in ref zero effect history caller unit caller-full inline dispatch lookup table far all far-loop distance far-link length hit root guards literal consume main-hit; do
    (cd "$project" && antt check -j 4 src)
done
antt-core --kernel both -j 4 --allow-native-ext nat,char,string \
    --show GraceZipRef.rt_f75_implements \
    --show GraceZipZero.simulation \
    --show GraceZipEffect.Adapter.general \
    --show GraceZipHistory.Single.simulate \
    --show GraceZipMulti.Bridge.reaches \
    --show GraceZipCaller.dispatch_repeat \
    --show GraceZipCaller.Thread.compose \
    --show GraceZipUnit.Bridge.simulate \
    --show GraceZipUnit.Bridge.reaches \
    --show GraceZipBulkFull.Bridge.simulate \
    --show GraceZipFullCaller.compose \
    --show GraceZipInline.Bridge.inline \
    --show GraceZipDispatch.execute \
    --show GraceZipDispatch.guard \
    --show GraceZipLookup.dispatch_match \
    --show GraceZipTable.execute \
    --show GraceZipAll.execute \
    --show GraceZipFarLoop.valid \
    --show GraceZipDistance.execute \
    --show GraceZipFarLink.valid \
    --show GraceZipLength.valid \
    --show GraceZipHit.direct \
    --show GraceZipHit.secondary \
    --show GraceZipRoot.direct \
    --show GraceZipRoot.secondary \
    --show GraceZipGuards.Switch.classify \
    --show GraceZipGuards.Match.direct \
    --show GraceZipGuards.Match.secondary \
    --show GraceZipLiteral.Dispatch.classify \
    --show GraceZipLiteral.Dispatch.literal \
    --show GraceZipLiteral.Match.direct \
    --show GraceZipLiteral.Match.secondary \
    --show GraceZipConsume.Dispatch.classify \
    --show GraceZipConsume.Match.direct \
    --show GraceZipConsume.Match.secondary \
    --show GraceZipMainHit.Dispatch.execute \
    --show GraceZipMainHit.Match.direct \
    --show GraceZipMainHit.Match.secondary \
    "$ANTT_CACHE_DIR"
