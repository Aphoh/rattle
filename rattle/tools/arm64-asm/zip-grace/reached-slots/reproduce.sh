#!/usr/bin/env bash
set -euo pipefail
base=$(cd "$(dirname "$0")" && pwd)
source_root=$(cd "$1" && pwd)
destination=$2
(cd "$base"; sha256sum --quiet -c SHA256SUMS)
mkdir "$destination"
cd "$destination"
mkdir tmp threads threads/src
tar -xzf "$base/threads-base.tar.gz" -C threads/src
(cd threads/src; sha256sum --quiet -c "$base/before.sha256"; patch -s -p7 --fuzz=0 <"$base/reached-slots.patch"; sha256sum --quiet -c "$base/after.sha256")
cp -R "$base/src" .
cp "$base/roots.txt" .
python3 "$base/mounts.py" "$source_root"
bash "$base/check.sh" clean
tail -1 clean.raw
bash "$base/replay.sh" checked | tee checked.log
for match in 'kernel: new' 'kernel: proved' 'checked: 8461 items' 'passed'; do grep -Fxq -- "$match" checked.raw; done
test "$(grep -c 'axioms: none' checked.raw)" = "$(wc -l < roots.txt)"
diff -u <(grep '^-- content hash of the statement of ' "$base/receipt/checked.log") <(grep '^-- content hash of the statement of ' checked.raw)
diff -u "$base/receipt/checked-objects.sha256" checked-objects.sha256
echo 'Verified both stock kernels and all 13 statement hashes.'
