#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# generate.sh: writes build/a64, which has the small backend and its proof for AArch64. The files are the
# same as for x86-64, but the mounts name isa/a64 and not isa/x64.

set -euo pipefail
cd "$(dirname "$0")/../../.."
here=bootstrap/isa/a64 out=build/a64

# A mount of x86-64 that a pattern below missed would check the wrong processor.
only_a64() {
  if grep -E 'isa/x64|"[^"]*bootstrap/(code|backend|proof)"' "$1" || ! grep -q 'isa/a64' "$1"; then
    echo "error: $1 has mounts of x86-64" >&2; exit 1
  fi
}

# An unchanged folder stays as it is, since another antt may be reading it.
settle() {
  if diff --recursive --brief --no-dereference "$out/$1.new" "$out/$1" &> /dev/null; then rm -rf "$out/$1.new"
  else rm -rf "${out:?}/$1"; mv "$out/$1.new" "$out/$1"; fi
}

for part in code backend proof; do
  new=$out/$part.new
  rm -rf "$new"
  mkdir -p "$new"
  cp -Rp "bootstrap/$part/src" "$new/src"
  sed -E 's|"\.\./isa/x64/|"../../bootstrap/isa/x64/|; s|"\.\./\.\./|"../../../|
    s|bootstrap/isa/x64/|bootstrap/isa/a64/|; s|bootstrap/(code\|backend\|proof)"|build/a64/\1"|' \
    "bootstrap/$part/antt-project.json" > "$new/antt-project.json"
  # The end theorem names the processor, so it has a version here.
  if [ $part = proof ]; then
    rm "$new/src/Theorem/X64.antt"
    cp -Rp $here/proof/. "$new/src"
    sed -i 's|^  "mounts": {$|&\n    "Rattle.a64_chip": "../../mounts/a64_chip",\n    "A64Floats": "../../../compiler/backend/arm64/floats",\n    "RattleFloats": "../../../logic/floats",\n    "RattleX86Arithmetic": "../../../compiler/backend/refinement/model/arithmetic",\n    "Rattle.a64_linux": "../../mounts/a64_linux",|' \
      "$new/antt-project.json"
    grep -q '"Rattle.a64_linux"' "$new/antt-project.json"
  fi
  only_a64 "$new/antt-project.json"
  settle $part
done

# The reference front end's stage 0, with this backend.
new=$out/stage0.new
rm -rf "$new"
mkdir -p "$new"
cp -Rp reference/stage0/src "$new/src"
sed -E 's|"\.\./\.\./|"../../../|; s|"\.\./mounts/|"../../../reference/mounts/|; s|"\.\."|"../../../reference"|
  s|bootstrap/isa/x64/|bootstrap/isa/a64/|; s|bootstrap/(code\|backend)"|build/a64/\1"|' \
  reference/stage0/antt-project.json > "$new/antt-project.json"
only_a64 "$new/antt-project.json"
settle stage0
