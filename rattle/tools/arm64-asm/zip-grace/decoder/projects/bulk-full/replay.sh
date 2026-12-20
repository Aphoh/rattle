#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
# Stage the exact-access project and the long distance-one proof in a scratch tree.
set -eu
here=$(CDPATH='' cd "$(dirname "$0")/.." && pwd)
top=$(CDPATH='' cd "$here/.." && pwd)
sandbox=$(mktemp -d "$here/bulk-full-stage.XXXXXXXX")
echo "Staging in $sandbox"
ln -s "$top/proof-base" "$sandbox/proof-base"
mkdir "$sandbox/elf"
cp -RL "$top/elf/antt-project.json" "$top/elf/src" "$sandbox/elf/"
export FIXTURE="${FIXTURE:-$top/fixture}"
export ANTT_CACHE_DIR="${ANTT_CACHE_DIR:-$here/bulk-full-cache}"
mkdir "$sandbox/cpu-proof"
cd "$sandbox/cpu-proof"
for p in lowering bindings leaf ref fill copy sites repeat near one one-ref access/abi mir26 match26 effect pad/proof history unit bulk-one bulk-run bulk-open bulk-full; do
  mkdir "${p##*/}"
  cp -R "$here/$p/src" "$here/$p/antt-project.json" "${p##*/}/"
done
cp "$here/repeat/check-repeat.py" repeat/
patch -p0 <"$here/access/rights.patch"
patch -p0 <"$here/pad/snapshot.patch"
patch -p0 <"$here/multi/sequence.patch"
patch -p0 <"$here/unit/exact.patch"
mkdir multi
cp -R "$here/multi/proof/src" "$here/multi/proof/antt-project.json" multi/
cp "$here/zero/src/Args.antt" proof/src/
if [ "${1:-}" != "--proof-only" ]; then
  python3 -B "$here/mir26/quote.py" "$FIXTURE/decompress.mir.gz"
fi
sed 's/(cd one-ref /(cd bulk-full /' "$here/replay.sh" >replay.sh
REPEAT_ONLY=1 REPEAT_REFINEMENT=1 sh replay.sh "$@"
