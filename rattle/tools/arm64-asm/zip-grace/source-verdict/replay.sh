#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
set -eu
test "$#" = 3
: "${ANTT_CLOSURE_EXPORTER:?Build the serializer from zip-grace/closure-exporter.patch}"
bundle=$(CDPATH='' cd "$(dirname "$0")" && pwd)
bazel_bin=$(realpath "$1")
frozen_bodies=$(realpath "$2")
mkdir -p "$3"
out=$(realpath "$3")
exporter=$(realpath "$ANTT_CLOSURE_EXPORTER")
cd "$out"
mkdir objects-input
python3 -B "$bundle/compare-bodies.py" "$frozen_bodies" "$bazel_bin" "$out"
python3 -B - "$bazel_bin" <<'PY'
from pathlib import Path
import sys

base = Path(sys.argv[1])
dest = Path('objects-input')
patterns = [
    'bazel/checked_linux_logic/*.oantt',
    'library/*/*.theorem.cache/*.oantt',
    'library/*/*.contracts.cache/*.oantt',
    'examples/zlib/*/*.cache/*.oantt',
    'examples/zlib/variants/lean_zip/*.cache/*.oantt',
    'third_party/*/*/*.cache/*.oantt',
]
files = sorted({path for pattern in patterns for path in base.glob(pattern) if path.is_file()})
programs = [p for p in files if p.name == 'Program.oantt']
assert programs == [base / 'examples/zlib/decompress/decompress.verdict.cache/Program.oantt'], programs
for index, source in enumerate(files):
    dest.joinpath(f'{index:05}.oantt').symlink_to(source.resolve())
PY
ulimit -s "$(ulimit -Hs)"
"$exporter" -j 4 --allow-native-ext nat,char,string --show Program.whole_releases --show Program.theorem     --export-closure objects-closure objects-input
(cd objects-closure && find . -maxdepth 1 -type f -name '*.oantt' -print0 | LC_ALL=C sort -z | xargs -0 sha256sum) >objects-closure.sha256
sha256sum objects-closure.sha256
[ "$(sha256sum objects-closure.sha256 | cut -d ' ' -f1)" = "$(sha256sum "$bundle/objects-closure.sha256" | cut -d ' ' -f1)" ]
antt-core --kernel both --hashes --step-limit 500000000 -j 4 --allow-native-ext nat,char,string     --show Program.whole_releases --show Program.theorem objects-closure >kernels.raw 2>&1
awk 'length($0)<3600 && /^(kernel:|checked:|"objects-closure":|native extensions enabled:|-- it rests on |passed$|-- content hash of the statement of "Program\.)/ {print}' kernels.raw
