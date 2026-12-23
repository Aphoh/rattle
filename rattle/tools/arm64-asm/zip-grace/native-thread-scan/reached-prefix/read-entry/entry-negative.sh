#!/usr/bin/env bash
set -euo pipefail
base=$(cd "$(dirname "$0")" && pwd)
cd "$1"
mkdir entry-negative
cp -R control src antt-project.json entry-negative
cp -R --reflink=auto cache entry-negative
cd entry-negative
mkdir tmp
python3 - <<'PY2'
from pathlib import Path
p=Path("src/SavedRead.antt")
s=p.read_text()
assert s.count("0xfffffffffffffff0 # 64")==2
p.write_text(s.replace("0xfffffffffffffff0 # 64", "0xffffffffffffffe0 # 64", 1))
PY2
if bash "$base/check.sh" mutated; then
  echo "incorrect frame displacement accepted" >&2
  exit 1
fi
grep -E 'SavedRead.antt:.*TypeMismatch.*through_setup' mutated.raw
