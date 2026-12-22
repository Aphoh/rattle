#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
gate=both
if [[ "$1" == --prepare-only ]]; then gate=prepare; shift; fi
here=$(cd "$(dirname "$0")" && pwd -P)
source_replay=$(cd "$1" && pwd -P)
work=$2
(cd "$here" && sha256sum --quiet -c SHA256SUMS)
mkdir "$work"
cd "$work"
mkdir tmp
export TMPDIR=$PWD/tmp
ulimit -s "$(ulimit -Hs)"
ln -s "$source_replay/joined" original
(cd original && sha256sum --quiet -c "$here/original.sha256")
echo "0a8e29d0a4f48b0ed97621fe8a47638f09015177f9091aa12aa2c775b233352e  $source_replay/transport.core.antt" |sha256sum -c -
cat "$source_replay/transport.core.antt" "$here/optimized.inc" >optimized.core.antt
echo '8028f056379cba82177726417ddb279ba84a30364419bfe61e37f59fe10da5cf  optimized.core.antt' |sha256sum -c -
tar -xzf "$here/optimizer-delta.tgz"
python3 -B "$here/restore.py"
(cd joined && sha256sum --quiet -c "$here/joined.sha256")
echo 'Restored 4,583 modules including the unchanged source-verdict Program.'
if [[ "$gate" == prepare ]]; then exit 0; fi
args=()
while IFS= read -r root; do args+=(--show "$root"); done <"$here/full-roots.txt"
"${ANTT_CORE:-antt-core}" --kernel both --hashes --step-limit 500000000 -j "${ANTT_JOBS:-4}" --allow-native-ext nat,char,string "${args[@]}" joined optimized.core.antt >full.raw 2>&1
python3 -B "$here/audit.py" full.raw full
sha256sum full.raw
