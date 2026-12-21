#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Rebuild the test-only producer with the pinned Linux x86-64 release.
set -euo pipefail
here=$(dirname "$(realpath "$0")")
archive=$(realpath "$1")
work=$(mktemp -d "${TMPDIR:-/tmp}/zip-units.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
ulimit -s "$(ulimit -Hs)"
check() { printf '%s  %s\n' "$1" "$2" | sha256sum -c -; }
check 785eedaa333ff6bd8cf800aea2c216a5715ce0336c94b8d62b95cafd8bfff35e "$archive"
check f33002fbf311d44a0c1d4df229dbcbed5bdb06e401a992fb12f615fdc35747e0 "$(command -v rattle)"
check d0c5009a2caf3a12c0257a93821281ee17e197efe77560d6b2658cbfbcccb6fe "$(command -v antt)"
check ee2b2e4119768ec6c220608d3225f2bc3598d4e947bd9022a5c4b9dc3f93553a "$here/bodies.tar.gz"
check fbfd322c5fce0522edb5d142e1fa77e44df786a3c4800898c7395ae05bc36623 "$here/rtb-order.txt"
tar -xzf "$archive" -C "$work" --strip-components=1
cd "$work/rattle"
python3 -B "$here/instrument.py"
mkdir -p build
# The compiler listing uses the term datatype and calls no external verifier.
# Use the same standalone facade as bootstrap/recheck/listing.sh.
bootstrap/recheck/without-antt.sh build/capture-antt
sed '/^    input=".*root .*"$/a\
    if [[ "$label" == compiler/antt ]]; then input="antt=build/capture-antt/lib.rt"; fi
' tools/arm64-asm/build.sh >tools/arm64-asm/capture-build.sh
grep -q 'build.*capture-antt' tools/arm64-asm/capture-build.sh
bash tools/arm64-asm/capture-build.sh
mkdir "$work/capture"
cd "$work/capture"
tar -xzf "$here/bodies.tar.gz"
sha256sum -c "$here/bodies.sha256"
mapfile -t deps <"$here/rtb-order.txt"
"$work/rattle/build/arm64_asm" --whole decompress.s decompress.rtb "${deps[@]}" >table.log
for f in complete.mir complete.terms table.log decompress.s;do
    gzip -cd "$here/$f.gz" | cmp - "$f"
    sha256sum "$f"
done
echo "Complete optimized MIR, quotation, item ledger and ARM assembly reproduced."
