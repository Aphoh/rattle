#!/usr/bin/env bash
set -euo pipefail
if (( $# < 2 || $# > 3 )); then
    echo "Usage: $0 PREPARED_CHECKSUM_BLOCK_PROJECT NEW_OUTPUT [PREPARED_FROZEN_HEADER_RESOURCES_PROJECT]" >&2
    exit 2
fi
bundle="$(cd "$(dirname "$0")" && pwd)"
checksum="$(cd "$1" && pwd)"
mkdir "$2"
out="$(cd "$2" && pwd)"
kind=standalone
parent=""
if (( $# == 3 )); then
    kind=wide
    parent="$(cd "$3" && pwd)"
fi
(cd "$bundle" && sha256sum --quiet -c SHA256SUMS)
mkdir "$out/src"
cp "$bundle/$kind/"*.antt "$out/src/"
python3 - "$checksum" "$parent" "$out" <<'PY'
from pathlib import Path
import json,sys
checksum, parent, out=map(Path,sys.argv[1:])
directory = parent if sys.argv[2] else checksum
project = json.loads((directory/"antt-project.json").read_text())
project["name"]="GraceDecoderAllocatorEntry"
project["mounts"]={k:str((directory/v).resolve()) for k,v in project["mounts"].items()}
project["mounts"]["ZipGraceChecksumBlock"]=str(checksum)
if sys.argv[2]:
    project["mounts"]["FrozenHeaderResources"]=str(parent)
(out/"antt-project.json").write_text(json.dumps(project,indent=2)+"\n")
PY
ulimit -s unlimited
export ANTT_CACHE_DIR="${ANTT_CACHE_DIR:-$out/cache}" ANTT_JOBS="${ANTT_JOBS:-2}"
"${ANTT:-antt}" check "$out/src"
