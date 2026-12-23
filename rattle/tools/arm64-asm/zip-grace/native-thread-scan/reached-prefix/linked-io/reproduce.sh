#!/usr/bin/env bash
set -euo pipefail
base=$(cd "$(dirname "$0")" && pwd)
source_root=$(cd "$1" && pwd)
target=$2
(cd "$base"; sha256sum --quiet -c SHA256SUMS)
(cd "$source_root/rattle/tools/arm64-asm/proofs"; sha256sum --quiet -c "$base/original.sha256")
mkdir "$target"
cd "$target"
mkdir tmp
python3 "$base/prepare.py" "$source_root"
cp -R "$base/src" .
cp "$base/roots.txt" .
(cd RattleThreads; patch -s --fuzz=0 -p1 < "$base/send.patch")
sed -E 's@^(--- a/|\+\+\+ b/)src/@\1Arm64/src/@;s@^(--- a/|\+\+\+ b/)refinement/src/@\1Arm64Refinement/src/@' "$base/io.patch" | patch -s --fuzz=0 -p1
bash "$base/check.sh" source
tail -1 source.raw
bash "$base/replay.sh" checked |tee checked.log
for match in "kernel: new" "kernel: proved" "checked: 14742 items" "passed"; do grep -Fxq -- "$match" checked.raw; done
test "$(grep -c 'axioms: none' checked.raw)" = "$(wc -l < roots.txt)"
diff -u <(grep '^-- content hash of the statement of ' "$base/receipt/checked.log") <(grep '^-- content hash of the statement of ' checked.raw)
diff -u "$base/receipt/checked-objects.sha256" checked-objects.sha256
while read -r line; do grep -Fxq -- "$line" checked.raw; done <"$base/legacy-statements"
echo 'Verified both stock kernels, all statement hashes and the complete object manifest.'
bash "$base/negative.sh"
