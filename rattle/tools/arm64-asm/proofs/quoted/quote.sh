#!/bin/sh
# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0
#
# quote.sh LISTING NAME BODIES...: writes into NAME/src, as modules of the library ArmMir<NAME>, the
# MIR that `arm64 --whole` compiles from those `.rtb` files: `main` and what it names. LISTING is
# compiler/cli/listing's executable. With CHECK=1 it only checks that the modules there are those.
set -eu
here=$(dirname "$(realpath "$0")")
listing=$(realpath "$1") name=$2
shift 2
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
"$listing" whole "$@" | python3 "$here/slice.py" > "$work/terms"
mkdir "$work/src"
: > "$work/src/Lib.antt"
env -C "$work" awk -v crates=Quoted-0.code -v terms=RattleGenerated.Terms \
  -f "$here/../../../../bootstrap/recheck/quote.awk" terms
main=$(sed -n '1s/^-- main //p' "$work/terms")
rm "$work/src/Indices.antt"
for f in "$work"/src/*.antt; do sed -i "s/\bBuild\./ArmMir$name./g" "$f"; done
{
  echo "pub mod Crates"
  printf '\n-- The id of `main`.\nfrom Prim.Native.Nat use ℕ\n'
} >> "$work/src/Lib.antt"
sed -i '/^from Prim/d' "$work/src/Lib.antt"
sed -i "1i from Prim.Native.Nat use ℕ" "$work/src/Lib.antt"
printf '\nabbrev pub main : ℕ\nmain = %s\n' "$main" >> "$work/src/Lib.antt"
if [ "${CHECK:-}" ]; then
  diff -r "$work/src" "$here/$name/src" > /dev/null ||
    { echo "error: $here/$name isn't the MIR of $*" >&2; exit 1; }
else
  rm -rf "$here/$name/src"
  mkdir -p "$here/$name"
  cp -r "$work/src" "$here/$name/src"
fi
