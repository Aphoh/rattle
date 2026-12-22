#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
set -eu

if [ "$#" -ne 2 ]; then
    echo "Usage: sh $0 PR27_SOURCE_ARCHIVE RETAINED_RTB_DIRECTORY" >&2
    exit 2
fi

scripts=$(CDPATH='' cd "$(dirname "$0")" && pwd)
rtbs=$(CDPATH='' cd "$2" && pwd)
(cd "$rtbs" && sha256sum --check --status "$scripts/rtb.SHA256SUMS")
unset ARM64_CHUNK_BYTES ARM64_TABLE_BYTES
printf '%s  %s\n' 785eedaa333ff6bd8cf800aea2c216a5715ce0336c94b8d62b95cafd8bfff35e "$1" |
    sha256sum --check --status
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/source"
tar xzf "$1" --strip-components=1 -C "$work/source"
cd "$work/source/rattle"
ulimit -s "$(ulimit -Hs)"
python3 -B "$scripts/instrument-fill-last-layout.py" tools/arm64-asm/src/whole.rt
tools/arm64-asm/build.sh >&2
set -- "$rtbs/decompress.rtb"
while IFS= read -r input; do
    set -- "$@" "$rtbs/$input"
done < "$scripts/rtb-order.txt"
build/arm64_asm --whole "$work/reproduced.s" "$@" > "$work/emitter.log"
(
    cd "$work"
    printf '%s  %s\n' 83671681842b8b74676a7c4c2e758a5beb84853826e6dfe92ee2d37e725d54cb reproduced.s |
        sha256sum --check --status
    grep '^zip fill-last ' emitter.log
    sha256sum reproduced.s
)
