#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
prepare_only=0
if [[ ${1:-} = --prepare-only ]]; then prepare_only=1; shift; fi
test "$#" = 1
projection=$(realpath "$1")
bundle=$(cd "$(dirname "$0")" && pwd)
checker=${ANTT_CORE:-antt-core}
work=$(mktemp -d "${TMPDIR:-/tmp}/zip-verdict-transport.XXXXXXXX")
printf 'Replay directory %s\n' "$work"
(cd "$bundle" && sha256sum -c --quiet SHA256SUMS)
cd "$work"
ulimit -s "$(ulimit -Hs)"
ln -s "$projection/combined" combined
(cd combined && sha256sum -c --quiet "$bundle/combined.sha256")
cp "$projection/finite.core.antt" .
printf '%s  %s\n' 8133fc21f42dcb4c1f841cb4564ab6e2e34f78ac38e0f986dc9c093437381fe3 finite.core.antt | sha256sum -c
tar -xzf "$bundle/transport-delta.tgz"
python3 -B "$bundle/restore.py"
(cd joined && sha256sum -c --quiet "$bundle/joined.sha256")
cat finite.core.antt "$bundle/transport.inc" >transport.core.antt
printf '%s  %s\n' 0a8e29d0a4f48b0ed97621fe8a47638f09015177f9091aa12aa2c775b233352e transport.core.antt | sha256sum -c
if [[ $prepare_only = 1 ]]; then exit 0; fi
show=()
while IFS= read -r root; do show+=(--show "$root"); done <"$bundle/roots.txt"
sha256sum "$(command -v "$checker")"
"$checker" --kernel both --hashes --step-limit 500000000 -j "${ANTT_JOBS:-5}" --allow-native-ext nat,char,string \
    "${show[@]}" joined transport.core.antt >kernels.raw 2>&1
python3 -B "$bundle/audit.py" kernels.raw
sha256sum kernels.raw

