#!/usr/bin/env bash
set -euo pipefail
base=$(cd "$(dirname "$0")" && pwd)
cd "$1"
mkdir negative
cp -R control src antt-project.json negative
cd negative
mkdir tmp
python3 - <<'PY'
from pathlib import Path
import json, re
j=Path('antt-project.json')
project=json.loads(j.read_text())
project['mounts']['ZipGraceThreadEntry']=str(Path('control').resolve())
j.write_text(json.dumps(project,indent=2)+'\n')
g=Path("control/src/GraphSet.antt")
text=g.read_text()
loc=re.search(r'cond \(eqb i 0\) (0x[0-9a-f]+)',text)
word=int(loc.group(1),16)
assert word & 1
g.write_text(text[:loc.start(1)]+hex(word^1)+text[loc.end(1):])
Path('src/Lib.antt').write_text('pub mod Masks\nuse ReachedNative.Masks\n')
PY
if bash "$base/check.sh" mutated; then
  echo "entry membership mutation accepted" >&2
  exit 1
fi
grep -E 'Masks.antt:.*(check0|Mismatch|NotEqual)' mutated.raw

