#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# compiler.sh OUTPUT_DIR. It builds the stage-1 bootstrap compiler for
# AArch64, and builds exprc with the x86-64 bootstrap compiler in
# build/stage1 (or REFERENCE), from the same sources. On AArch64 Linux, run
#   tools/arm64-asm/tests/compile-exprc.sh OUTPUT_DIR/bootstrap actual
#   (cd actual && sha256sum -c OUTPUT_DIR/expected.sha256)
# from the rattle folder: the AArch64 compiler must write the same files.
set -euo pipefail
export LC_ALL=C

if [[ $# != 1 ]]; then
    echo "usage: $0 OUTPUT_DIR" >&2
    exit 2
fi
mkdir -p "$1"
out=$(cd "$1" && pwd)
tests=$(cd "$(dirname "$0")" && pwd)
cd "$tests/../../.."
export RATTLE=${RATTLE:-$PWD/build/rattle}
reference=${REFERENCE:-$PWD/build/stage1/bootstrap}
source "$tests/crates.sh"

mkdir -p "$out/crates"
compile "$tests/rattle-aarch64" "$out/crates" compiler/cli/bootstrap bodies > /dev/null
main=
bodies=()
for crate in $(crates compiler/cli/bootstrap); do
    file=$out/crates/$(name "$crate")
    mv -f "$file.bodies" "$file.rtb"
    if [[ $crate == compiler/cli/bootstrap ]]; then main=$file.rtb; else bodies+=("$file.rtb"); fi
done
"$tests/../arm64" --whole -o "$out/bootstrap" "$main" "${bodies[@]}"

"$tests/compile-exprc.sh" "$reference" "$out/expected"
(cd "$out/expected" && sha256sum -- *) > "$out/expected.sha256"
# The CLI writes an x86-64 program, which runs here.
echo '1 2 add 7 mul neg' | "$out/expected/cli" > "$out/program"
chmod +x "$out/program"
[[ $("$out/program") == -21 ]]
