#!/bin/bash
set -euo pipefail
if [[ $# != 1 ]]; then
    echo "usage: bash replay.sh PREPARED_GRACE_SOURCE_WITH_REFUSAL_ENTRY_DELTA" >&2
    exit 2
fi
original="$(cd "$1" && pwd)"
cd "$(dirname "$0")"
bundle="$PWD"
: "${ANTT:=antt}" "${ANTT_CORE:=antt-core}" "${ANTT_CLOSURE_EXPORTER:=export-closure}"
: "${ANTT_JOBS:=2}" "${CC:=cc}" "${REPLAY_OUT:=$bundle/replay-output}"
export ANTT_JOBS
mkdir -p "$REPLAY_OUT"
out="$(cd "$REPLAY_OUT" && mktemp -d "$PWD/run.XXXXXXXX")"
: "${ANTT_CACHE_DIR:=$out/cache}"
mkdir -p "$ANTT_CACHE_DIR"
ANTT_CACHE_DIR="$(cd "$ANTT_CACHE_DIR" && pwd)"
export ANTT_CACHE_DIR
ulimit -s "$(ulimit -Hs)"
(cd "$original" && sha256sum -c "$bundle/receipts/INPUT.sha256" && sha256sum -c "$bundle/receipts/REFUSAL-ENTRY.sha256")
if [[ "$(stat -c %d "$original")" == "$(stat -c %d "$out")" ]]; then
    cp -al "$original" "$out/source"
else
    cp -a "$original" "$out/source"
fi
(
    cd "$out/source"
    while read -r digest relative; do
        cp "$relative" "$relative.transport-patch-input"
        mv "$relative.transport-patch-input" "$relative"
    done < "$bundle/receipts/INPUT.sha256"
    patch -p1 --fuzz=0 < "$bundle/transport.patch"
    sha256sum -c "$bundle/receipts/PATCHED.sha256"
)
(cd "$original" && sha256sum -c "$bundle/receipts/INPUT.sha256")
cp -a "$bundle/refusal-entry" "$bundle/transport" "$out/"
cd "$out"
python3 "$bundle/prepare.py"

"$CC" -shared -fPIC -o "$out/trace.so" "$bundle/trace.c" -ldl
LD_PRELOAD="$out/trace.so" "$ANTT" check "$out/transport/src" > elaboration.log 2> cache-reads.log
mkdir exact-cache
sed -n 's/^REPLAY_MODULE //p' cache-reads.log | sort -u | while IFS= read -r path; do
    if [[ $path != *.decls.oantt && -f $path ]]; then ln -s "$path" exact-cache/; fi
done
show=()
while IFS= read -r name; do show+=(--show "$name"); done < "$bundle/receipts/ROOTS.txt"
"$ANTT_CLOSURE_EXPORTER" -j "$ANTT_JOBS" --allow-native-ext nat,char,string "${show[@]}"     --export-closure objects exact-cache > export.log 2>&1
(cd objects && find . -name '*.oantt' -type f -print0 | sort -z | xargs -0 sha256sum) > objects.sha256
"$ANTT_CORE" --kernel both -j "$ANTT_JOBS" --allow-native-ext nat,char,string "${show[@]}" objects > both.raw 2>&1
awk 'length($0) < 1600 && /^(kernel:|checked:|native extensions|"objects"|-- it rests|passed)/' both.raw > both.log
cat export.log both.log
printf 'Replay artifacts are in %s\n' "$out"

