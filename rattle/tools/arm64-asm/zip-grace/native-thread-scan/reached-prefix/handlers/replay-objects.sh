#!/usr/bin/env bash
set -euo pipefail
if (( $# != 1 )); then
    echo "Usage: $0 EXTRACTED_OBJECTS_DIRECTORY" >&2
    exit 2
fi
bundle="$(cd "$(dirname "$0")" && pwd)"
(cd "$1" && sha256sum -c --quiet "$bundle/objects.sha256")
show=()
while IFS= read -r root; do show+=(--show "ReachedNative.$root"); done < "$bundle/roots.txt"
ulimit -s unlimited
"${ANTT_CORE:-antt-core}" --kernel both -j "${ANTT_JOBS:-2}" --allow-native-ext nat,char,string "${show[@]}" "$1"
