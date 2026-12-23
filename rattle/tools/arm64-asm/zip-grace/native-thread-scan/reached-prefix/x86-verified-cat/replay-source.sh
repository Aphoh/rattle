#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
if (( $# != 2 )); then
    echo "Usage: $0 PREPARED_X86_HELD_SEND_PROJECT NEW_PRIVATE_OUTPUT" >&2
    exit 2
fi
bundle="$(cd "$(dirname "$0")" && pwd)"
basis="$(cd "$1" && pwd)"
mkdir "$2"
cd "$2"
(cd "$bundle" && sha256sum --quiet -c SHA256SUMS)
cp -R "$bundle/src" .
cp "$bundle/cat" .
python3 "$bundle/record-bytes.py" "$basis/antt-project.json"
cmp "$bundle/src/Packed.antt" src/Packed.antt
ulimit -s unlimited
export ANTT_CACHE_DIR="${ANTT_CACHE_DIR:-$PWD/cache}" ANTT_JOBS="${ANTT_JOBS:-2}"
"${ANTT:-antt}" check src
