#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
prepare_only=0
if [[ ${1:-} = --prepare-only ]]; then prepare_only=1; shift; fi
test "$#" = 1
original=$(realpath "$1")
bundle=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/zip-verdict-projection.XXXXXXXX")
printf 'Replay directory %s\n' "$work"
checker=${ANTT_CORE:-antt-core}
(cd "$bundle" && sha256sum -c --quiet SHA256SUMS)
(cd "$original" && sha256sum -c --quiet "$bundle/../objects-closure.sha256")
cd "$work"
ulimit -s "$(ulimit -Hs)"
ln -s "$original" objects-closure
tar -xzf "$bundle/combined-delta.tgz"
python3 -B restore.py
(cd combined && sha256sum -c --quiet "$bundle/combined.sha256")
cp "$bundle"/{finite.py,names.txt,bound2.core.antt} .
python3 -B finite.py >finite.core.antt
printf '%s  %s\n' 8133fc21f42dcb4c1f841cb4564ab6e2e34f78ac38e0f986dc9c093437381fe3 finite.core.antt | sha256sum -c
if [[ $prepare_only = 1 ]]; then exit 0; fi
roots=(Program.whole_releases Program.theorem ZipGraceOptimizer.ProjectedSelection.source_prunes_to_projection
  ZipGraceOptimizer.InputVerdict.verdict_at_input ZipGraceOptimizer.Drop.limits
  GraceZipVerdict.entry_bodies_agree GraceZipVerdict.statics_agree GraceZipVerdict.bound_correct GraceZipVerdict.bound_whole
  GraceZipVerdict.original_at_input GraceZipVerdict.tame GraceZipVerdict.matching_0 GraceZipVerdict.all_items_agree GraceZipVerdict.actual_prunes)
show=()
for name in "${roots[@]}"; do show+=(--show "$name"); done
sha256sum "$(command -v "$checker")"
"$checker" --kernel both --hashes --step-limit 500000000 -j "${ANTT_JOBS:-4}" --allow-native-ext nat,char,string \
  "${show[@]}" combined finite.core.antt >kernels.raw 2>&1
python3 -B "$bundle/audit.py" kernels.raw
sha256sum kernels.raw
