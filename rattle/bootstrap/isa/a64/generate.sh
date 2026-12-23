#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# generate.sh: writes build/a64, which has the small backend and its proof for AArch64. The files are
# those of bootstrap/{code,backend,proof}. Only the mounts differ: they name isa/a64 and not isa/x64.

set -euo pipefail
cd "$(dirname "$0")/../../.."
for part in code backend proof; do
  new=build/a64/$part.new old=build/a64/$part
  rm -rf "$new"
  mkdir -p "$new"
  cp -Rp "bootstrap/$part/src" "$new/src"
  sed -E 's|"\.\./isa/x64/|"../../bootstrap/isa/x64/|; s|"\.\./\.\./|"../../../|
    s|bootstrap/isa/x64/|bootstrap/isa/a64/|; s|bootstrap/(code\|backend\|proof)"|build/a64/\1"|' \
    "bootstrap/$part/antt-project.json" > "$new/antt-project.json"
  # An unchanged folder stays as it is, since another antt may be reading it.
  if diff --recursive --brief "$new" "$old" &> /dev/null; then rm -rf "$new"; else rm -rf "$old"; mv "$new" "$old"; fi
done
