#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Build the example sources as they are, including their standard library.
set -euo pipefail
cd "$(dirname "$0")/../../.."
source bootstrap/steps.sh
export PATH="$PWD/build:$PATH"
prefix=${CROSS_COMPILE-aarch64-linux-gnu-}
source tools/arm64-asm/tests/layout.sh
variant=${1:-faster}
[[ $# -le 2 && (${2:-} == "" || ${2:-} == --amd64) ]] || exit 2
case $variant in
    faster) codec=examples/zlib/variants/faster:codec ;;
    lean-zip) codec=examples/zlib/variants/lean_zip:codec ;;
    *) echo "expected faster or lean-zip" >&2; exit 2 ;;
esac
out=build/arm64-test/zlib/$variant
mkdir -p "$out"

# Follow the bootstrap's dependency graph, resolving the one Bazel select
# in examples/zlib/BUILD.bazel. Both choices have the crate name "codec".
declare -A built
compile_crate() {
    local crate=$1 dep c input
    if [[ $crate == examples/zlib:codec ]]; then crate=$codec; fi
    if [[ -n ${built[$crate]:-} ]]; then return; fi
    built[$crate]=1
    c=$(name "$crate")
    input="$c=$(root "$crate")"
    for dep in $(dependencies "$crate"); do
        compile_crate "$dep"
        input+=",$(name "$dep")"
    done
    source_step rattle "$out" "$crate" interface &
    local iface=$!
    source_step rattle "$out" "$crate" codegen-interface
    wait "$iface"
    source_step rattle "$out" "$crate" bodies
    mv "$out/$c.bodies" "$out/$c.rtb"
    case $c in
        compress|decompress|round_trip)
            if [[ $with_host == yes ]]; then
                rattle build --unproved -O3 --crate-name "$c" --output "$out/$c.amd64" \
                    --library-crates core,os,access,heap,global,alloc,std "${sources[@]}" "$input"
            fi
            ;;
        *) deps+=("$out/$c.rtb"); sources+=("$input") ;;
    esac
}

with_host=no
if [[ ${2:-} == --amd64 ]]; then with_host=yes; fi
sources=()
deps=()
for app in round_trip compress decompress; do
    compile_crate "examples/zlib/$app"
    echo "Linking $variant/$app"
    tools/arm64-asm/arm64 --whole -o "$out/$app" "$out/$app.rtb" "${deps[@]}"
    (
        cd "$out"
        check_layout "$app" EXEC
        if grep -Eq 'INTERP|DYNAMIC' segments; then exit 1; fi
        read_elf -r "$app" > resolved
        grep -q 'no relocations' resolved
        "${prefix}nm" -u "$app" > undefined
        [[ ! -s undefined ]]
        sha256sum "$app"
    )
done
cp tools/arm64-asm/tests/zlib-run.sh "$out/"
tar czf "$out/native.tar.gz" -C "$out" compress decompress round_trip zlib-run.sh
echo "$out/native.tar.gz"
