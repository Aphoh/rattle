#!/usr/bin/env bash
set -euo pipefail
if (( $# != 2 )); then
    echo "Usage: $0 STANDALONE_OBJECTS_DIRECTORY WIDE_OBJECTS_DIRECTORY" >&2
    exit 2
fi
bundle="$(cd "$(dirname "$0")" && pwd)"
(cd "$bundle" && sha256sum --quiet -c SHA256SUMS)
ulimit -s unlimited
replay() {
    local input=$1 manifest=$2 roots=$3 root
    local args=()
    (cd "$input" && sha256sum --quiet -c "$bundle/$manifest")
    while IFS= read -r root; do args+=(--show "$root"); done < "$bundle/$roots"
    "${ANTT_CORE:-antt-core}" --kernel both --hashes --step-limit 500000000 -j "${ANTT_JOBS:-3}"         --allow-native-ext nat,char,string "${args[@]}" "$input"
}
replay "$1" objects.sha256 roots.txt
replay "$2" wide-objects.sha256 wide-roots.txt
