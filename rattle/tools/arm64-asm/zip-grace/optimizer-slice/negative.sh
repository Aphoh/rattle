#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
root=$(cd "$1" && pwd -P)
cd "$root"
test -f extension/src/Lib.antt
mkdir negative
cp -R extension/src extension/antt-project.json negative/
cd negative
python3 -B - <<'PY'
from pathlib import Path
p=Path('src/Lib.antt')
s=p.read_text()
old='from ZipGraceCompleteMir.Mir7 use item177 as new_177'
new='from ZipGraceCompleteMir.Mir6 use item103 as new_177'
assert s.count(old)==1
p.write_text(s.replace(old,new))
PY
export TMPDIR=$root/tmp ANTT_CACHE_DIR=$root/cache ANTT_JOBS=3
ulimit -s "$(ulimit -Hs)"
if "${ANTT:-antt}" check . >rejection.raw 2>&1; then
    echo 'Incorrect callee unexpectedly accepted' >&2
    exit 1
fi
grep '^./src/Lib.antt:' rejection.raw | head -8 | cut -c1-180
grep -q 'row_177' rejection.raw
grep -Eq '^./src/Lib.antt: .* [1-9][0-9]* rejected' rejection.raw
echo 'The source checker rejected the swapped allocator target in row_177.'

