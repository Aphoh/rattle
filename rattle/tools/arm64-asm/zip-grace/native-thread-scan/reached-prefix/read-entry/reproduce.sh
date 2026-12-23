#!/usr/bin/env bash
set -euo pipefail
base=$(cd "$(dirname "$0")" && pwd)
source_root=$(cd "$1" && pwd)
destination=$2
(cd "$base"; sha256sum --quiet -c SHA256SUMS)
mkdir "$destination"
cd "$destination"
mkdir tmp
cp -R "$base/src" "$base/control" .
cp "$base/roots.txt" .
python3 "$base/prepare.py" "$source_root"
(cd GraceZipWholeSvc/src && sha256sum --quiet -c "$base/before.sha256")
(cd GraceZipLinkRegister/src && sha256sum --quiet -c "$base/link-register.sha256")
patch --fuzz=0 -s GraceZipWholeSvc/src/Safe.antt <"$base/low32.patch"
(cd GraceZipReturnSlotSyscalls/src && sha256sum --quiet -c "$base/slot-syscalls.sha256")
(cd GraceZipWholeSvc/src && sha256sum --quiet -c "$base/after-low32.sha256")
(cd GraceZipWholeSvc/src && patch --fuzz=0 -s -p1 <"$base/output.patch")
(cd GraceZipWholeSvc/src && sha256sum --quiet -c "$base/after.sha256")
(cd GraceZipWholeSvc/src && patch --fuzz=0 -s -p1 <"$base/read.patch")
(cd GraceZipWholeSvc/src && sha256sum --quiet -c "$base/after-read.sha256")
sha256sum --quiet -c "$base/siblings.sha256"
patch --fuzz=0 -s GraceZipLinkRegister/src/Slots.antt <"$base/watch.patch"
bash "$base/check.sh" source
tail -1 source.raw
bash "$base/replay.sh" checked | tee checked.log
for match in 'kernel: new' 'kernel: proved' 'checked: 23389 items' 'passed'; do grep -Fxq -- "$match" checked.raw; done
test "$(grep -c 'axioms: none' checked.raw)" = "$(wc -l < roots.txt)"
diff -u <(grep '^-- content hash of the statement of ' "$base/receipt/entries.log") <(grep '^-- content hash of the statement of ' checked.raw)
diff -u "$base/receipt/entries-objects.sha256" checked-objects.sha256
echo 'Verified both stock kernels, all statement hashes, and the exact object manifest.'

