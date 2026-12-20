#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
# Stage the main hit with all checked dispatch dependencies.
set -eu
here=$(CDPATH='' cd "$(dirname "$0")/.." && pwd)
top=$(CDPATH='' cd "$here/.." && pwd)
sandbox=$(mktemp -d "$here/main-hit-stage.XXXXXXXX")
echo "Staging in $sandbox"
ln -s "$top/proof-base" "$sandbox/proof-base"
mkdir "$sandbox/elf"
cp -RL "$top/elf/antt-project.json" "$top/elf/src" "$sandbox/elf/"
export FIXTURE="${FIXTURE:-$top/fixture}"
export ANTT_CACHE_DIR="${ANTT_CACHE_DIR:-$here/main-hit-cache}"
mkdir "$sandbox/cpu-proof"
cd "$sandbox/cpu-proof"
for p in lowering bindings leaf ref fill copy sites repeat near one one-ref access/abi mir26 match26 effect pad/proof history caller inline dispatch lookup table far all far-loop distance far-link length hit root guards literal consume main-hit; do
  mkdir "${p##*/}"
  cp -R "$here/$p/src" "$here/$p/antt-project.json" "${p##*/}/"
done
cp "$here/repeat/check-repeat.py" repeat/
patch -p0 <"$here/access/rights.patch"
patch -p0 <"$here/pad/snapshot.patch"
patch -p0 <"$here/multi/sequence.patch"
mkdir multi
cp -R "$here/multi/proof/src" "$here/multi/proof/antt-project.json" multi/
cp "$here/zero/src/Args.antt" proof/src/
if [ "${1:-}" != "--proof-only" ]; then
  python3 -B "$here/mir26/quote.py" "$FIXTURE/decompress.mir.gz"
  python3 -B "$here/caller/quote.py" "$FIXTURE/decompress.mir.gz"
  python3 -B "$here/dispatch/quote.py" "$FIXTURE/decompress.mir.gz"
  python3 -B "$here/far-loop/quote.py" "$FIXTURE/decompress.mir.gz"
  python3 -B "$here/main-hit/quote.py" "$FIXTURE/decompress.mir.gz"
  python3 -B "$here/consume/quote.py" "$FIXTURE/decompress.mir.gz"
  python3 -B "$here/literal/quote.py" "$FIXTURE/decompress.mir.gz"
  python3 -B "$here/guards/quote.py" "$FIXTURE/decompress.mir.gz"
  python3 -B "$here/root/quote.py" "$FIXTURE/decompress.mir.gz"
  python3 -B "$here/hit/quote.py" "$FIXTURE/decompress.mir.gz"
  python3 -B "$here/length/quote.py" "$FIXTURE/decompress.mir.gz"
  python3 -B "$here/distance/quote.py" "$FIXTURE/decompress.mir.gz"
fi
sed 's/(cd one-ref /(cd main-hit /' "$here/replay.sh" >replay.sh
REPEAT_ONLY=1 REPEAT_REFINEMENT=1 sh replay.sh "$@"
