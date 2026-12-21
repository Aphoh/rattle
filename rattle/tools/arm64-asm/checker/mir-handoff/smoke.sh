#!/usr/bin/env bash
set -euo pipefail
cd "${RATTLE_LOGIC_SOURCE:-/scratch/upstream-3237c1496/rattle}"
export PATH=/scratch/bin:$PATH
ulimit -s "$(ulimit -Hs)"
source bootstrap/steps.sh
emitter=/scratch/source/rattle/build/arm64_asm
work=/scratch/mir-smoke-exact-logic
mkdir -p "$work"
hash_logic > "$work/logic.hashes"

sed -En '/name = "(compiler_logic|stated_logic|logic|linux_logic)"/,/^\)/ s|.*"//(.*)": "(.*)",|\1 \2|p' bazel/BUILD.bazel |
    sed 's|^antt:std|antt/lib|; s|^antt:native|antt/lib/native|; s|^antt:reals|antt/lib/reals|; s|^antt:text|antt/lib/native-text|; s|^antt:|antt/port/|; s|^logic/linux/table|build/call-table|' > "$work/libraries"
if ! grep -q ' RattleLinuxHost$' "$work/libraries"; then
    echo 'logic/linux/host RattleLinuxHost' >> "$work/libraries"
fi
opts=(--logic-hashes "$work/logic.hashes")
: > "$work/logic.hashes"
while read -r folder name; do
    opts+=(--logic "$name=$PWD/$folder/src")
    mapfile -t modules < <(find -L "$folder/src" -name '*.antt' -printf '%P\n' | sort)
    bash bazel/hash_library.sh "$name" "$folder/src" "${modules[@]}" >> "$work/logic.hashes"
done < "$work/libraries"
cat > "$work/answer.rt" <<'RT'
#[lang = "prelude"] pub mod prelude {}

fn main() -> u8
    ensures { result ≡ 42 }
{
    42
}
RT
cat > "$work/Proofs.antt" <<'ANTT'
from RattleGenerated.Prelude use ThisTarget
mod proofs ⦃this_target : ThisTarget⦄ where
from Rattle.answer.crate.needs use main-returns-goal
pub main-returns {𝓁} : main-returns-goal {𝓁}
main-returns known = grind_qf
ANTT
common=(--crate-name answer --library-crates answer --threads 8 --untracked)
rattle theorem "${common[@]}" "${opts[@]}" --antt "Lib.antt=$work/Proofs.antt" --output "$work/answer.theorem" "$work/answer.rt"
rattle verdict "${common[@]}" "${opts[@]}" --mir --output "$work/answer.mir" "$work/answer.theorem"
sha256sum "$work/answer.theorem" "$work/answer.mir"
"$emitter" --mir "$work/answer.mir" "$work/answer.s"
printf 'not a MIR file\n' > "$work/bad.mir"
if "$emitter" --mir "$work/bad.mir" "$work/bad.s"; then
    echo "malformed MIR was accepted" >&2
    exit 1
fi
test ! -e "$work/bad.s"
sha256sum "$emitter" "$work/answer.s"

rm -f "$work/answer.amd64" "$work/answer.arm64"
rattle verdict "${common[@]}" "${opts[@]}" --output "$work/answer.amd64" "$work/answer.theorem"
status=0
"$work/answer.amd64" || status=$?
test "$status" -eq 42
echo "AMD64 program exit: $status"
ARM64_ASM="$emitter" bash /scratch/source/rattle/tools/arm64-asm/arm64 --mir -o "$work/answer.arm64" "$work/answer.mir"
aarch64-linux-gnu-readelf -hl "$work/answer.arm64"
sha256sum "$work/answer.amd64" "$work/answer.arm64"
