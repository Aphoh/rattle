#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
if (( $# != 3 )); then
    echo "Usage: $0 PREPARED_GRACE_SOURCE SEND_TAR_GZ NEW_PRIVATE_OUTPUT" >&2
    exit 2
fi
bundle="$(cd "$(dirname "$0")" && pwd)"
source="$(cd "$1" && pwd)"
send="$(realpath "$2")"
mkdir "$3"
cd "$3"
work="$PWD"

(cd "$bundle" && sha256sum -c --quiet SHA256SUMS)
(cd "$source" && sha256sum -c --quiet "$bundle/source-basis.sha256")
printf '%s  %s\n' "$(cut -d ' ' -f 1 "$bundle/send-input.sha256")" "$send" | sha256sum -c
mkdir send threads
tar -xzf "$send" -C send
(cd send/bundle && sha256sum -c --quiet SHA256SUMS)
(
    cd threads
    python3 -B ../send/bundle/prepare.py "$source"
    patch --batch --fuzz=0 -s -p1 < ../send/bundle/send.patch
)
python3 -B "$bundle/prepare.py" "$source" "$bundle"

ulimit -s unlimited
export ANTT_CACHE_DIR="${ANTT_CACHE_DIR:-$work/cache}" ANTT_JOBS="${ANTT_JOBS:-2}"
antt check src > source.log 2>&1
antt check linux_tests/src > native.log 2>&1
args=()
while IFS= read -r root; do args+=(--show "$root"); done < "$bundle/roots.txt"
export-closure -j "$ANTT_JOBS" --allow-native-ext nat,char,string "${args[@]}" --export-closure objects "$ANTT_CACHE_DIR" > export.log
(cd objects && find . -name '*.oantt' -type f -print0 | sort -z | xargs -0 sha256sum) > objects.sha256
if [[ -f "$bundle/objects.sha256" ]]; then diff -u "$bundle/objects.sha256" objects.sha256; fi
antt-core --kernel both --hashes --step-limit 500000000 -j "$ANTT_JOBS" --allow-native-ext nat,char,string     "${args[@]}" objects > stock.raw 2>&1
awk 'length($0)<650 && /^(kernel:|checked:|native extensions|"objects":|-- it rests on |-- content hash of the statement of |passed$)/ {print}' stock.raw
