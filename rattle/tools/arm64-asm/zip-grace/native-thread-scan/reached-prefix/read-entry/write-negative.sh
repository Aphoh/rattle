#!/usr/bin/env bash
set -euo pipefail
base=$(cd "$(dirname "$0")" && pwd)
cd "$1"
mkdir output-negative
cp -R control src antt-project.json output-negative
cd output-negative
mkdir tmp
python3 - <<'PY'
from pathlib import Path
f=Path('src/Output.antt')
old=f.read_text()
assert old.count('(64 # 16)') == 1
f.write_text(old.replace('(64 # 16)', '(63 # 16)'))
Path('src/Lib.antt').write_text('pub mod WriteReply\npub mod Output\nuse ReachedNative.Output\n')
PY
if bash "$base/check.sh" mutated; then
  echo "changed write setup accepted" >&2
  exit 1
fi
grep -E 'Output.antt:.*(fetch_setup|setup_ok)' mutated.raw
