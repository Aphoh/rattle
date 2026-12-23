#!/bin/bash
set -euo pipefail
if [[ $# != 2 ]]; then
    echo "usage: bash replay.sh PREPARED_GRACE_SOURCE FROZEN_STATIC_MAIN_DELTA_TGZ" >&2
    exit 2
fi
original="$(cd "$1" && pwd)"
base_delta="$(realpath "$2")"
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

printf '%s  %s\n' 70b5eb6faeff0a173d03e9faaacae44fd582e1cc4bede71aa2b662e341e08084 "$base_delta" | sha256sum -c
mkdir "$out/base-delta"
tar -xzf "$base_delta" -C "$out/base-delta"
if [[ "$(stat -c %d "$original")" == "$(stat -c %d "$out")" ]]; then
    cp -al "$original" "$out/source"
else
    cp -a "$original" "$out/source"
fi
(cd "$original" && sha256sum -c "$out/base-delta/receipts/UPSTREAM.sha256")
python3 "$out/base-delta/strengthen.py" "$out/source"
(cd "$out/source" && sha256sum -c "$bundle/receipts/INPUT.sha256")
(
    cd "$out/source"
    # Break any hard links before passing these files to the patch utility.
    while read -r digest relative; do
        cp "$relative" "$relative.refusal-patch-input"
        mv "$relative.refusal-patch-input" "$relative"
    done < "$bundle/receipts/INPUT.sha256"
    patch -p1 --fuzz=0 < "$bundle/refusal-entry.patch"
    sha256sum -c "$bundle/receipts/PATCHED.sha256"
)
(cd "$original" && sha256sum -c "$out/base-delta/receipts/UPSTREAM.sha256")
cp -a "$bundle/entry-check" "$out/entry-check"
python3 "$bundle/prepare.py" "$out/source" "$out/entry-check"

# An existing cache can have old dependents of a strengthened interface.
# Record precisely which object files the elaborator reads before exporting.
"$CC" -shared -fPIC -o "$out/trace.so" "$bundle/trace.c" -ldl
LD_PRELOAD="$out/trace.so" "$ANTT" check "$out/entry-check/src" > "$out/elaboration.log" 2> "$out/cache-reads.log"
mkdir "$out/exact-cache"
sed -n 's/^REPLAY_MODULE //p' "$out/cache-reads.log" | sort -u | while IFS= read -r path; do
    if [[ $path != *.decls.oantt && -f $path ]]; then ln -s "$path" "$out/exact-cache/"; fi
done
show=()
while IFS= read -r name; do show+=(--show "$name"); done < "$bundle/receipts/ROOTS.txt"
cd "$out"
"$ANTT_CLOSURE_EXPORTER" -j "$ANTT_JOBS" --allow-native-ext nat,char,string "${show[@]}"     --export-closure objects exact-cache > export.log 2>&1
(cd objects && find . -name '*.oantt' -type f -print0 | sort -z | xargs -0 sha256sum) > objects.sha256
"$ANTT_CORE" --kernel both -j "$ANTT_JOBS" --allow-native-ext nat,char,string "${show[@]}" objects > both.raw 2>&1
awk 'length($0) < 1600 && /^(kernel:|checked:|native extensions|"objects"|-- it rests|passed)/' both.raw > both.log
cat export.log both.log
printf 'Replay artifacts are in %s\n' "$out"

