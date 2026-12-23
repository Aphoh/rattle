#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
if (( $# != 2 )); then
    echo "Usage: $0 PREPARED_REDUCED_HANDLER_PROJECT NEW_PRIVATE_PROJECT" >&2
    exit 2
fi
bundle="$(cd "$(dirname "$0")" && pwd)"
basis="$(cd "$1" && pwd)"
mkdir "$2"
cd "$2"
work="$PWD"
(cd "$bundle" && sha256sum --quiet -c SHA256SUMS)
(cd "$basis" && sha256sum --quiet -c "$bundle/basis.sha256")
grep -Fxq "pub mod HandlerRestores" "$basis/src/Lib.antt"
cp -R "$basis/src" "$basis/control" "$basis/GraceZipLinkRegister" "$basis/GraceZipReturnSlotSyscalls"     "$basis/GraceZipWholeSvc" "$basis/antt-project.json" .
python3 - "$basis" "$bundle" <<'PY'
from pathlib import Path
import json
import shutil
import subprocess
import sys

basis, bundle = map(Path, sys.argv[1:])
work = Path.cwd()
config_file = work / "antt-project.json"
config = json.loads(config_file.read_text())
mounts = config["mounts"]
local = {"ZipGraceThreadEntry": "control",
         "GraceZipLinkRegister": "GraceZipLinkRegister",
         "GraceZipReturnSlotSyscalls": "GraceZipReturnSlotSyscalls",
         "GraceZipWholeSvc": "GraceZipWholeSvc"}
for name, directory in local.items():
    mounts[name] = str(work / directory)
startup = Path(mounts["ZipGraceProcessStartup"])
source = startup.parent / "zip-process-main-tail-check"
subprocess.run(["sha256sum", "--quiet", "-c", str(bundle / "probe-basis.sha256")], cwd=source, check=True)
destination = work / "ZipGraceProcessMainTail"
shutil.copytree(source, destination)
project_file = destination / "antt-project.json"
project = json.loads(project_file.read_text())
for name, path in project["mounts"].items():
    mounts.setdefault(name, str((source / path).resolve()))
mounts["ZipGraceProcessMainTail"] = str(destination)
project["mounts"] = {name: mounts[name] for name in project["mounts"]}
for directory in local.values():
    path = work / directory / "antt-project.json"
    child = json.loads(path.read_text())
    child["mounts"] = {name: mounts.get(name, str((basis / directory / value).resolve()))
                       for name, value in child["mounts"].items()}
    path.write_text(json.dumps(child, indent=2)+"\n")
project_file.write_text(json.dumps(project, indent=2)+"\n")
config_file.write_text(json.dumps(config, indent=2)+"\n")
PY
patch --batch --fuzz=0 -s -p1 < "$bundle/probe-restore.patch"
cp "$bundle/MainLimitRestore.antt" src/
printf '\npub mod MainLimitRestore\n' >> src/Lib.antt
ulimit -s unlimited
export ANTT_JOBS="${ANTT_JOBS:-2}" ANTT_CACHE_DIR="${ANTT_CACHE_DIR:-$work/cache}"
"${ANTT:-antt}" check ZipGraceProcessMainTail/src
"${ANTT:-antt}" check src
