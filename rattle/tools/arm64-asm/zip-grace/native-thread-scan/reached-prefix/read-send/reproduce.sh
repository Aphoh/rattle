#!/usr/bin/env bash
set -euo pipefail
base=$(cd "$(dirname "$0")" && pwd)
source_root=$(cd "$1" && pwd)
target=$2
(cd "$base"; sha256sum --quiet -c SHA256SUMS)
mkdir "$target"
cd "$target"
mkdir tmp
python3 "$base/prepare.py" "$source_root"
patch --fuzz=0 -s -p1 <"$base/send.patch"
cat >>src/Lib.antt <<'END'

use RattleThreads.Proofs.Steps.Calling
use RattleThreads.Proofs.Steps.Transfers
use RattleThreads.Proofs.Steps.User
use RattleThreads.Proofs.Steps.Sound
use RattleThreads.Proofs.Theorem as ProcessTheorem
END
cp "$base/roots.txt" .
bash "$base/check.sh" source
tail -1 source.raw
bash "$base/replay.sh" checked |tee checked.log
for match in "kernel: new" "kernel: proved" "checked: 8440 items" "passed"; do grep -Fxq -- "$match" checked.raw; done
test "$(grep -c 'axioms: none' checked.raw)" = "$(wc -l < roots.txt)"
diff -u <(grep '^-- content hash of the statement of ' "$base/receipt/carried.log") <(grep '^-- content hash of the statement of ' checked.raw)
diff -u "$base/receipt/carried-objects.sha256" checked-objects.sha256
echo 'Verified both stock kernels, all statement hashes and the complete object manifest.'
