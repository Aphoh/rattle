#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail

if (( $# != 3 )); then
    echo 'usage: replay.sh BASELINE_TREE CURRENT_TREE NEW_OUTPUT' >&2
    exit 2
fi
baseline=$(cd "$1" && pwd -P)
current=$(cd "$2" && pwd -P)
mkdir "$3"
work=$(cd "$3" && pwd -P)
ulimit -s "$(ulimit -Hs)"
jobs=${ANTT_JOBS:-3}
runtime=Mounted_runtime_theory.specs.Lemmas.Theorem
linker=Mounted_linux.specs.Lemmas.Linked

check() (
    mode=$1
    prepared=$2
    mkdir -p "$work/$mode/"{src,cache,tmp}
    cd "$work/$mode"
    export ANTT_CACHE_DIR="$PWD/cache" TMPDIR="$PWD/tmp"
    python3 -B - "$prepared" <<'PY'
import json
import sys
from pathlib import Path

mounts = Path(sys.argv[1]) / "rattle/build/mounts"
mappings = {f"Rattle.{name}": str(mounts / name) for name in ("linux", "runtime_theory")}
configuration = {
    "name": "X86FileLinkEvidence",
    "mounts": mappings,
    "native-extensions": ["nat", "char", "string"],
}
Path("antt-project.json").write_text(json.dumps(configuration, indent=2) + "\n")
PY

    core_names=backed_is_executable
    link_names=linked_is_executable
    roots=("$runtime.Core.backed_is_executable" "$linker.linked_is_executable"
        "$runtime.compiled_is_executable")
    if [[ $mode == current ]]; then
        core_names+=', backed_links_file'
        link_names+=', linked_file_is_executable'
        roots+=("$runtime.Core.backed_links_file" "$linker.linked_file_is_executable")
    fi
    printf 'pub from Rattle.runtime_theory.specs.Lemmas.Theorem.Core use %s\n' "$core_names" > src/Lib.antt
    printf 'pub from Rattle.linux.specs.Lemmas.Linked use %s\n' "$link_names" >> src/Lib.antt
    printf 'pub from Rattle.runtime_theory.specs.Lemmas.Theorem use compiled_is_executable\n' >> src/Lib.antt

    args=()
    for root in "${roots[@]}"; do args+=(--show "$root"); done
    "${ANTT:-antt}" check --no-advice -j "$jobs" src/Lib.antt > source.log 2>&1
    "${EXPORT_CLOSURE:-export-closure}" -j "$jobs" --allow-native-ext nat,char,string \
        "${args[@]}" --export-closure objects cache > export.log 2>&1
    "${ANTT_CORE:-antt-core}" --kernel both --hashes --step-limit 500000000 -j "$jobs" \
        --allow-native-ext nat,char,string "${args[@]}" objects > stock.raw 2>&1
    grep -E 'kernel:|^checked:|^-- content hash of the statement|axioms:' stock.raw > stock.log
    test "$(grep -Fc 'axioms: none' stock.log)" = "${#roots[@]}"
    printf 'passed\n' >>stock.log
    grep -F 'statement of' stock.log | head -3 > prior-statements.log
)
check baseline "$baseline"
check current "$current"
cmp "$work/baseline/prior-statements.log" "$work/current/prior-statements.log"
cat "$work/current/stock.log"
