#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
if (( $# != 2 )); then
    echo "Usage: $0 SOURCE_VERDICT_OBJECTS_DIRECTORY ELF_PROOF_OBJECTS_DIRECTORY" >&2
    exit 2
fi
bundle="$(cd "$(dirname "$0")" && pwd)"
(cd "$bundle" && sha256sum --quiet -c SHA256SUMS)
ulimit -s unlimited
replay() {
    local objects=$1
    local manifest=$2
    local names=$3
    shift 3
    local args=() root
    (cd "$objects" && sha256sum --quiet -c "$bundle/$manifest")
    while IFS= read -r root; do args+=(--show "$root"); done < "$bundle/$names"
    "${ANTT_CORE:-antt-core}" --kernel both --hashes --step-limit 500000000 -j "${ANTT_JOBS:-3}"         --allow-native-ext nat,char,string "${args[@]}" "$objects"
}
replay "$1" verdict-objects.sha256 roots.txt
replay "$2" image-objects.sha256 image-roots.txt
