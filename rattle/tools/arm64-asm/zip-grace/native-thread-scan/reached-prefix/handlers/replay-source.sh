#!/usr/bin/env bash
set -euo pipefail
if (( $# != 2 )); then
    echo "Usage: $0 PREPARED_SIGACTION_SITE NEW_PRIVATE_OUTPUT" >&2
    exit 2
fi
bundle="$(cd "$(dirname "$0")" && pwd)"
basis="$(cd "$1" && pwd)"
mkdir "$2"
work="$(cd "$2" && pwd)"
(cd "$basis" && sha256sum -c "$bundle/basis-files.sha256")
mkdir "$work/src"
cp "$basis/src/"*.antt "$bundle/additions/"*.antt "$work/src/"
cat >> "$work/src/Lib.antt" <<'ANTT'

pub mod Handlers

pub mod PipeIngress

pub mod PipeRegisters

pub mod PipeProgress
ANTT
python3 - "$basis/antt-project.json" "$work/antt-project.json" <<'PY'
import json
from pathlib import Path
import sys

source, destination = map(Path, sys.argv[1:])
config = json.loads(source.read_text())
mounts = config["mounts"]
for name, path in mounts.items():
    mounts[name] = str((source.parent / path).resolve())
if "ZipGraceMainEntry" not in mounts:
    mounts["ZipGraceMainEntry"] = str(
        Path(mounts["ZipGraceProcessStartup"]).parent / "zip-main-entry-check")
for name, path in mounts.items():
    if not Path(path).is_dir():
        raise SystemExit(f"Missing prepared mount {name}: {path}")
destination.write_text(json.dumps(config, indent=2) + "\n")
PY
ulimit -s unlimited
export ANTT_JOBS="${ANTT_JOBS:-2}"
if [[ -z "${ANTT_CACHE_DIR:-}" ]]; then export ANTT_CACHE_DIR="$work/cache"; fi
"${ANTT:-antt}" check "$work/src"
