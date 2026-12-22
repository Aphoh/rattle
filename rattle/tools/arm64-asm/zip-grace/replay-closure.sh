#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
set -eu
bundle=$(CDPATH='' cd "$(dirname "$0")" && pwd)
cache=$(realpath "$1")
antt_sources=$(realpath "$2")
jobs=$3
kernel_only=$4
scratch=$(mktemp -d "${TMPDIR:-/tmp}/rattle-proof-closure.XXXXXXXX")
trap 'rm -rf "$scratch"' EXIT
exporter=${ANTT_CLOSURE_EXPORTER:-}
if [ -z "$exporter" ]; then
    mkdir "$scratch/source"
    cp -a "$antt_sources/." "$scratch/source/"
    (
        cd "$scratch/source"
        patch --batch --forward --fuzz=0 -p1 < "$bundle/closure-exporter.patch"
        cargo build --locked --release -j "$jobs" -p antt-core --target-dir "$scratch/target" \
            --config profile.release.lto=false --config profile.release.codegen-units=16
    )
    exporter=$scratch/target/release/antt-core
fi
set --
while IFS= read -r root; do set -- "$@" --show "$root"; done < "$bundle/closure-roots.txt"
test "$#" -gt 0
"$exporter" -j "$jobs" --allow-native-ext nat,char,string "$@" --export-closure "$scratch/objects" "$cache"
(
    cd "$scratch/objects"
    find . -maxdepth 1 -type f -name '*.oantt' -print0 |
        LC_ALL=C sort -z | xargs -0 sha256sum > "$scratch/objects.sha256"
)
printf 'Proof closure manifest SHA-256 %s\n' "$(sha256sum "$scratch/objects.sha256" | cut -d ' ' -f1)"
if [ "$kernel_only" -eq 1 ]; then set --; fi
# Keep the exporter out of the trusted path. Use the installed, unmodified kernels.
antt-core --kernel both --hashes -j "$jobs" --allow-native-ext nat,char,string "$@" "$scratch/objects"
