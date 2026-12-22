#!/bin/bash
set -euo pipefail
if [[ $# != 2 ]]; then
    echo "usage: bash replay.sh PREPARED_GRACE_SOURCE PLACEMENT_REPLAY_TAR_GZ" >&2
    exit 2
fi
src="$(cd "$1" && pwd)"
placement="$(realpath "$2")"
cd "$(dirname "$0")"
bundle="$PWD"
: "${ANTT:=antt}" "${ANTT_CORE:=antt-core}" "${ANTT_CLOSURE_EXPORTER:=export-closure}"
: "${ANTT_JOBS:=1}" "${CC:=cc}" "${REPLAY_OUT:=$bundle/replay-output}"
export ANTT_JOBS
mkdir -p "$REPLAY_OUT"
out="$(cd "$REPLAY_OUT" && mktemp -d "$PWD/run.XXXXXXXX")"
: "${ANTT_CACHE_DIR:=$out/cache}"
mkdir -p "$ANTT_CACHE_DIR"
ANTT_CACHE_DIR="$(cd "$ANTT_CACHE_DIR" && pwd)"
export ANTT_CACHE_DIR
ulimit -s "$(ulimit -Hs)"
printf '%s  %s\n' 85d5256367d7562809bf3123076a0ea6db67416924c307f8ee2a0494c481f5f3 "$placement" | sha256sum -c
(cd "$src" && sha256sum -c "$bundle/receipts/UPSTREAM.sha256")
if [[ "$(stat -c %d "$src")" == "$(stat -c %d "$out")" ]]; then
    cp -al "$src" "$out/source"
else
    cp -a "$src" "$out/source"
fi
python3 "$bundle/strengthen.py" "$out/source"
(cd "$src" && sha256sum -c "$bundle/receipts/UPSTREAM.sha256")
cp -a "$bundle/entry-check" "$out/entry-check"
mkdir "$out/base-placement"
tar -xzf "$placement" -C "$out/base-placement"
(cd "$src" && sha256sum -c "$out/base-placement/receipts/SOURCE.sha256")
python3 "$out/base-placement/prepare.py" "$out/source"
python3 "$out/entry-check/prepare.py" "$out/source" "$out/base-placement"

# Export from the exact import closure. A reused cache can also contain obsolete
# dependents of the four strengthened interfaces. The tracer selects opened
# objects only; the stock checker independently checks every exported item.
"$CC" -shared -fPIC -o "$out/trace.so" "$bundle/trace.c" -ldl
root="$out/entry-check/src"
LD_PRELOAD="$out/trace.so" "$ANTT" check "$root" > "$out/traced.stdout" 2> "$out/traced.stderr"
mkdir "$out/exact-cache"
sed -n 's/^REPLAY_MODULE //p' "$out/traced.stderr" | sort -u | while IFS= read -r path; do
    if [[ $path == *.decls.oantt ]]; then continue; fi
    if [[ -f "$path" ]]; then ln -s "$path" "$out/exact-cache/"; fi
done
shopt -s nullglob
cached=("$out/exact-cache/"*.oantt)
if (( ${#cached[@]} == 0 )); then
    echo "No opened proof cache files were recorded in $out/traced.stderr" >&2
    exit 1
fi
show=()
for name in all_static_ranges_fit main_initial_static_cells linked_launch_keeps_initial_statics carry_file_bytes_to_main carry_zero_bytes_to_main main_ledger_matches; do
    show+=(--show "FrozenStaticMain.$name")
done
cd "$out"
"$ANTT_CLOSURE_EXPORTER" -j "$ANTT_JOBS" --allow-native-ext nat,char,string "${show[@]}"     --export-closure objects exact-cache > export.log 2>&1
(cd objects && find . -name '*.oantt' -type f -print0 | sort -z | xargs -0 sha256sum) > objects.sha256
"$ANTT_CORE" --kernel both -j "$ANTT_JOBS" --allow-native-ext nat,char,string "${show[@]}" objects > both.raw 2>&1
awk 'length($0) < 1600 && /^(kernel:|checked:|native extensions|"objects"|-- it rests|passed)/' both.raw > both.log
cat export.log both.log
printf 'Replay artifacts are in %s\n' "$out"

