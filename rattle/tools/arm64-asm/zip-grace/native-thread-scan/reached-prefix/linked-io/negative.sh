#!/usr/bin/env bash
set -euo pipefail
base=$(cd "$(dirname "$0")" && pwd)
cmp src/Frozen.antt "$base/src/Frozen.antt"
trap 'cp "$base/src/Frozen.antt" src/Frozen.antt' EXIT
cat >>src/Frozen.antt <<'ANTT'

pub forged_read : (rest : Image) → words_match_image (wrong_movz rest) 0x4383a8 (ioWords reading) ≡ true
unfolding X86User.Proofs.Unfold.all words_match_image file raw_byte packed_at BitVec.toNat
forged_read _ = refl
ANTT
if bash "$base/check.sh" negative; then echo 'Unsafe acceptance of changed MOVZ' >&2; exit 1; fi
grep -m1 'forged_read' negative.raw
grep -Eq 'src/Frozen.antt:[0-9]+:[0-9]+: .*forged_read' negative.raw
echo 'Rejected the forged read bound to the MOVZ #64 mutation.'
