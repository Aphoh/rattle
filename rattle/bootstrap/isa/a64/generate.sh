#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# generate.sh: writes build/a64, which has the runtime, the small backend and their proofs for AArch64.
# The files are the same as for x86-64, but the mounts name isa/a64 and not isa/x64, and the runtime
# has Processor.antt from here. bootstrap/mounts/generate.sh has to run first.

set -euo pipefail
cd "$(dirname "$0")/../../.."
here=bootstrap/isa/a64 out=build/a64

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
    s|bootstrap/isa/x64/|bootstrap/isa/a64/|; s|bootstrap/(code\|backend\|proof)"|build/a64/\1"|
    s|build/mounts/(runtime\|runtime_theory\|listing)"|build/a64/\1"|' \
    "bootstrap/$part/antt-project.json" > "$new/antt-project.json"
  # The end theorem names the processor, so it has a version here.
  if [ $part = proof ]; then
    rm "$new/src/Theorem/X64.antt"
    cp -Rp $here/proof/. "$new/src"
    sed -i 's|^  "mounts": {$|&\n    "A64Chip": "../../../compiler/backend/arm64/chip",\n    "A64Floats": "../../../compiler/backend/arm64/floats",\n    "RattleFloats": "../../../logic/floats",\n    "RattleX86Arithmetic": "../../../compiler/backend/refinement/model/arithmetic",\n    "A64Linux": "../../../compiler/backend/arm64/linux",|' \
      "$new/antt-project.json"
  fi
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
settle stage0

for part in runtime runtime_theory listing; do
  new=$out/$part.new
  rm -rf "$new"
  cp -RP "build/mounts/$part" "$new"
  sed -E 's|"\.\./(runtime\|runtime_theory\|listing)"|"@/\1"|; s|"\.\./([a-z])|"../../mounts/\1|; s|"@/|"../|' \
    "build/mounts/$part/antt-project.json" > "$new/antt-project.json"
  if [ $part = runtime ]; then
    rm "$new/src/specs/Processor.antt"
    ln -s ../../../../../$here/runtime/Processor.antt "$new/src/specs/Processor.antt"
  fi
  settle $part
done
