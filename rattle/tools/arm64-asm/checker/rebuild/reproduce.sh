#!/usr/bin/env bash
# Run on Linux x86-64 with the rattle-3237c1496 release and binutils 2.42.
set -euo pipefail

if (($# != 3)); then
    echo "usage: $0 PR27_SOURCE_ARCHIVE RTB_DIRECTORY NEW_OUTPUT_DIRECTORY" >&2
    exit 2
fi

scripts=$(cd -- "$(dirname -- "$0")" && pwd)
archive=$(realpath -- "$1")
rtbs=$(cd -- "$2" && pwd)
mkdir -- "$3"
out=$(cd -- "$3" && pwd)
printf '%s  %s\n' 785eedaa333ff6bd8cf800aea2c216a5715ce0336c94b8d62b95cafd8bfff35e "$archive" |
    sha256sum --check --status
(cd "$rtbs" && sha256sum --check --status "$scripts/rtb.SHA256SUMS")
unset ARM64_CHUNK_BYTES ARM64_TABLE_BYTES

mkdir -- "$out/source"
tar xzf "$archive" --strip-components=1 -C "$out/source"
cd "$out/source/rattle"
ulimit -s "$(ulimit -Hs)"

inputs=("$rtbs/decompress.rtb")
while IFS= read -r rtb; do
    inputs+=("$rtbs/$rtb")
done < "$scripts/rtb-order.txt"

tools/arm64-asm/build.sh > "$out/baseline-build.log" 2>&1
build/arm64_asm --whole "$out/baseline.s" "${inputs[@]}"
ARM64_ASM="$PWD/build/arm64_asm" tools/arm64-asm/arm64 --whole -o "$out/baseline.elf" "${inputs[@]}"
printf '%s  %s\n' \
    83671681842b8b74676a7c4c2e758a5beb84853826e6dfe92ee2d37e725d54cb "$out/baseline.s" \
    3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866 "$out/baseline.elf" |
    sha256sum --check

python3 -B "$scripts/change-emitter.py" tools/arm64-asm/src/whole.rt
tools/arm64-asm/build.sh > "$out/variant-build.log" 2>&1
build/arm64_asm --whole "$out/variant.s" "${inputs[@]}"
ARM64_ASM="$PWD/build/arm64_asm" tools/arm64-asm/arm64 --whole -o "$out/variant.elf" "${inputs[@]}"

for build in baseline variant; do
    "${CROSS_COMPILE-aarch64-linux-gnu-}objdump" -d --disassemble=rt_f28 \
        "$out/$build.elf" > "$out/$build-table.dis"
done

python3 - "$out" <<'PY'
from pathlib import Path
import re
import sys

output = Path(sys.argv[1])
baseline = (output / "baseline.s").read_text()
variant = (output / "variant.s").read_text()
prefix, table = baseline.split("rt_f28:\n", 1)
body, suffix = table.split(".size rt_f28,", 1)
old = "movz x15,#57984\nsub sp,sp,x15\n"
new = "movz x16,#58000\nsub sp,sp,x16\n"
if body.count(old) != 1 or variant != prefix + "rt_f28:\n" + body.replace(old, new) + ".size rt_f28," + suffix:
    raise SystemExit("the emitted assembly differs beyond the expected Table::new frame reservation")
if (output / "baseline.elf").read_bytes() == (output / "variant.elf").read_bytes():
    raise SystemExit("the rebuilt ELFs are identical")
def words(label: str) -> dict[str, str]:
    disassembly = (output / f"{label}-table.dis").read_text()
    return dict(re.findall(r"^\s*([0-9a-f]+):\s+([0-9a-f]{8})\s", disassembly, re.MULTILINE))


original_words = words("baseline")
expected_old = {"4219bc": "d29c500f", "4219c0": "cb2f63ff"}
expected_changes = {"4219bc": "d29c5210", "4219c0": "cb3063ff"}
if any(original_words.get(pc) != word for pc, word in expected_old.items()):
    raise SystemExit("the baseline frame instructions are unexpected")
if words("variant") != original_words | expected_changes:
    raise SystemExit("the linked Table::new machine words differ beyond the expected frame instructions")
PY

sha256sum "$out/variant.s" "$out/variant.elf"
