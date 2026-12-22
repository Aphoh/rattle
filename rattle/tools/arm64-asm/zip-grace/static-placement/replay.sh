#!/bin/bash
set -euo pipefail
if [[ $# != 1 ]]; then
    echo "usage: bash replay.sh PREPARED_GRACE_SOURCE" >&2
    exit 2
fi
src="$(cd "$1" && pwd)"
cd "$(dirname "$0")"
bundle="$PWD"
: "${ANTT:=antt}" "${ANTT_CORE:=antt-core}" "${ANTT_CLOSURE_EXPORTER:=export-closure}" "${ANTT_JOBS:=2}"
: "${REPLAY_OUT:=$bundle/replay-output}"
mkdir -p "$REPLAY_OUT"
REPLAY_OUT="$(cd "$REPLAY_OUT" && pwd)"
export ANTT_JOBS
: "${ANTT_CACHE_DIR:=$REPLAY_OUT/cache}"
export ANTT_CACHE_DIR
mkdir -p "$ANTT_CACHE_DIR"
ANTT_CACHE_DIR="$(cd "$ANTT_CACHE_DIR" && pwd)"
ulimit -s "$(ulimit -Hs)"
python3 prepare.py "$src"
(cd "$src" && sha256sum -c "$bundle/receipts/SOURCE.sha256")

run_project() {
    local project="$1"
    shift
    local out="$REPLAY_OUT/$project"
    mkdir -p "$out"
    local show=()
    local root
    for root in "$@"; do show+=(--show "$project.$root"); done
    "$ANTT" check "$project/src" > "$out/elaboration.log" 2>&1
    local fresh
    fresh="$(mktemp -d "$out/closure.XXXXXXXX")"
    "$ANTT_CLOSURE_EXPORTER" -j "$ANTT_JOBS" --allow-native-ext nat,char,string         "${show[@]}" --export-closure "$fresh/objects" "$ANTT_CACHE_DIR" > "$out/export.log" 2>&1
    (
        cd "$fresh/objects"
        find . -type f -name '*.oantt' -print0 | sort -z | xargs -0 sha256sum
    ) > "$out/objects.sha256"
    "$ANTT_CORE" --kernel both -j "$ANTT_JOBS" --allow-native-ext nat,char,string         "${show[@]}" "$fresh/objects" > "$out/both.raw" 2>&1
    awk 'length($0) < 1600 && /^(kernel:|checked:|native extensions|"[^"]*objects"|-- it rests|passed)/'         "$out/both.raw" > "$out/both.log"
    cat "$out/export.log" "$out/both.log"
}

run_project FrozenStaticPlacement compacted_initial_memory compacted_static_layouts ledger_zero_at_elf_entry
run_project FrozenStaticZeroInit elf_bss_zero allocator_flag_bss_agrees     scavenge_bss_agrees scavenge_reserve_bss_agrees scavenge_slot_37_bss_agrees     scavenge_slot_38_bss_agrees scavenge_slot_39_bss_agrees heap_pointer_table_bss_agrees     heap_request_table_bss_agrees scavenge_slot_43_bss_agrees scavenge_slot_44_bss_agrees     scavenge_slot_45_bss_agrees
file_roots=()
for index in 0 1 2 3 4 5 6 14 15 16 40 47 48 49 50 51 52 53; do file_roots+=("object_${index}_agrees"); done
run_project FrozenStaticFileInit "${file_roots[@]}" ledger_agrees

