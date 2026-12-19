#!/bin/bash
# Build test MIR with the same library interfaces as the host compiler.
set -euo pipefail
cd "$(dirname "$0")/../../.."
source bootstrap/steps.sh
export PATH="$PWD/build:$PATH"
out=build/arm64-test
mkdir -p "$out"
rattle=tools/arm64-asm/tests/rattle-aarch64
for crate in $(crates library/std); do
    source_step $rattle "$out" "$crate" interface &
    source_step $rattle "$out" "$crate" codegen-interface
    wait $!
    source_step $rattle "$out" "$crate" bodies
    mv "$out/$(name "$crate").bodies" "$out/$(name "$crate").rtb"
done
common=(--library-crates core,os,access,heap,global,alloc,std)
for dep in core std; do
    common+=(--interface "$out/$dep.interface" --codegen-interface "$out/$dep.codegen-interface")
done
for input in hello arith kv math whole; do
    rattle bodies "${common[@]}" --crate-name "$input" --output "$out/$input.rtb" "tools/arm64-asm/tests/$input.rt"
done
rattle interface "${common[@]}" --crate-name math --output "$out/math.rti" \
    --codegen-output "$out/math.rtc" tools/arm64-asm/tests/math.rt
rattle bodies "${common[@]}" --crate-name app --output "$out/app.rtb" \
    --interface "$out/math.rti" --codegen-interface "$out/math.rtc" tools/arm64-asm/tests/app.rt

# Exercise both SP adjustment and local accesses beyond the 12-bit scaled
# load/store immediate. Keep the source generator small.
{
    echo '#[unconfined]'
    echo 'fn main() -> u8 {'
    echo '    let n0: u64 = 0;'
    for ((i=1; i<=2200; ++i)); do
        echo "    let n$i = n$((i-1)) + 1;"
    done
    echo '    if n2200 == 2200 { 0 } else { 1 }'
    echo '}'
} > "$out/large.rt"
rattle bodies "${common[@]}" --crate-name large --output "$out/large.rtb" "$out/large.rt"

echo 'pub fn wide(x: u128) -> u128 { x }' > "$out/wide.rt"
rattle bodies "${common[@]}" --crate-name wide --output "$out/wide.rtb" "$out/wide.rt"
