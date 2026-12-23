#!/usr/bin/env bash
set -euo pipefail
base=$(cd "$(dirname "$0")" && pwd)
cd "$1"
mkdir read-negative
cp -R control src antt-project.json cache read-negative
cd read-negative
mkdir tmp
python3 - <<'PY'
from pathlib import Path
f=Path('src/ReadMachine.antt')
old=f.read_text()
assert old.count('(63 # 16)') == 1
f.write_text(old.replace('(63 # 16)', '(64 # 16)'))
PY
if bash "$base/check.sh" mutated; then
  echo "changed read setup accepted" >&2
  exit 1
fi
grep -E 'ReadMachine.antt:.*TypeMismatch.*fetch_setup' mutated.raw

