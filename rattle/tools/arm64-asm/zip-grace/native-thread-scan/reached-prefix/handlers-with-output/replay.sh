#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
if (( $# != 3 )); then
    echo "Usage: $0 PREPARED_GRACE_SOURCE PUBLISHED_WRITE_RESTORES NEW_PRIVATE_OUTPUT" >&2
    exit 2
fi
bundle="$(cd "$(dirname "$0")" && pwd)"
source="$(cd "$1" && pwd)"
published="$(cd "$2" && pwd)"
mkdir "$3"
cd "$3"
work="$PWD"

if [[ -f "$bundle/SHA256SUMS" ]]; then (cd "$bundle" && sha256sum --quiet -c SHA256SUMS); fi
(cd "$published" && sha256sum --quiet -c SHA256SUMS)
(cd "$published/single-actor" && sha256sum --quiet -c SHA256SUMS)
while read -r expected executable; do
    actual_path="$(command -v "$executable")"
    printf '%s  %s\n' "$expected" "$actual_path"
done < "$bundle/tools.sha256" | sha256sum -c
cp -R "$published/src" "$published/control" .
cp "$published/single-actor/SingleActor.antt" src/
sed -i '1ipub mod SingleActor' src/Lib.antt
mkdir tmp
python3 -B "$published/prepare.py" "$source"
(cd GraceZipWholeSvc/src && sha256sum --quiet -c "$published/before.sha256")
(cd GraceZipLinkRegister/src && sha256sum --quiet -c "$published/link-register.sha256")
(cd GraceZipReturnSlotSyscalls/src && sha256sum --quiet -c "$published/slot-syscalls.sha256")
patch --fuzz=0 -s GraceZipWholeSvc/src/Safe.antt < "$published/low32.patch"
(cd GraceZipWholeSvc/src && sha256sum --quiet -c "$published/after-low32.sha256")
(cd GraceZipWholeSvc/src && patch --batch --fuzz=0 -s -p1 < "$published/output.patch")
(cd GraceZipWholeSvc/src && sha256sum --quiet -c "$published/after.sha256")
sha256sum --quiet -c "$bundle/basis.sha256"

patch --batch --fuzz=0 -s -p1 < "$bundle/patch/Safe.patch"
patch --batch --fuzz=0 -s -p1 < "$bundle/patch/Prefix.patch"
cp "$bundle/addition/SigactionSite.antt" GraceZipWholeSvc/src/
printf '\npub mod SigactionSite\n' >> GraceZipWholeSvc/src/Lib.antt
for mod in Handlers PipeIngress PipeRegisters PipeProgress HandlerRestores; do
    cp "$bundle/addition/$mod.antt" src/
    printf '\npub mod %s\n' "$mod" >> src/Lib.antt
done
python3 -B - <<'PY'
import json
from pathlib import Path
project = Path("antt-project.json")
config = json.loads(project.read_text())
mounts = config["mounts"]
mounts["ZipGraceMainEntry"] = str(
    Path(mounts["ZipGraceProcessStartup"]).parent / "zip-main-entry-check")
project.write_text(json.dumps(config, indent=2) + "\n")
PY
export ANTT_CACHE_DIR="$work/cache" TMPDIR="$work/tmp" ANTT_JOBS="${ANTT_JOBS:-2}"
ulimit -s unlimited
antt check src >source.log 2>&1
args=()
while IFS= read -r root; do args+=(--show "$root"); done <"$bundle/roots.txt"
export-closure -j "$ANTT_JOBS" --allow-native-ext nat,char,string "${args[@]}" --export-closure objects cache >export.log 2>&1
(cd objects && find . -type f -name '*.oantt' -print0 | sort -z | xargs -0 sha256sum) > objects.sha256
if [[ -f "$bundle/objects.sha256" ]]; then diff -u "$bundle/objects.sha256" objects.sha256; fi
antt-core --kernel both --hashes --step-limit 500000000 -j "$ANTT_JOBS" --allow-native-ext nat,char,string     "${args[@]}" objects > stock.raw 2>&1
awk 'length($0)<700 && /^(kernel:|checked:|native extensions|"objects":|-- it rests on |-- content hash of the statement of |passed$)/ {print}' stock.raw > stock.log
test "$(grep -c '^-- it rests on .* axioms: none$' stock.log)" = "$(wc -l < "$bundle/roots.txt")"
if [[ -f "$bundle/statement-hashes.txt" ]]; then
    grep -Fxf "$bundle/prior-statement-hashes.txt" "$bundle/statement-hashes.txt" | sort -u | diff -u "$bundle/prior-statement-hashes.txt" -
    diff -u "$bundle/statement-hashes.txt" <(grep '^-- content hash of the statement of ' stock.log)
fi
tail -1 source.log
cat export.log stock.log
