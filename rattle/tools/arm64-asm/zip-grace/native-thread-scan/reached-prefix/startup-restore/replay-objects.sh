#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
bundle="$(cd "$(dirname "$0")" && pwd)"
(cd "$bundle" && sha256sum -c --quiet SHA256SUMS)
(cd "$1" && sha256sum -c --quiet "$bundle/objects.sha256")
args=()
while IFS= read -r root; do args+=(--show "$root"); done < "$bundle/roots.txt"
ulimit -s unlimited
"${ANTT_CORE:-antt-core}" --kernel both --hashes --step-limit 500000000 -j "${ANTT_JOBS:-2}"     --allow-native-ext nat,char,string "${args[@]}" "$1"
