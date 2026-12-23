#!/usr/bin/env bash
set -euo pipefail
base=$(cd "$(dirname "$0")" && pwd)
cd "$1"
mkdir negative
cp antt-project.json roots.txt negative
cp -R src negative
cd negative
mkdir tmp
# Replace the source no-spawn proof by a claim that the host uses legacy page size.
sed -i 's/use inr$/use inl/; s/(inr no_spawn)/(inl width)/' src/Lib.antt
grep -q '(inl width)' src/Lib.antt
if bash "$base/check.sh" impossible; then
  echo "unsound width substitution accepted" >&2
  exit 1
fi
grep -E 'src/Lib.antt:.*(Mismatch|NotEqual|≡ 4096|65536)' impossible.raw
