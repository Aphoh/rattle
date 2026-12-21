#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Reuse the parent producer, adding the tables immediately before apply.
set -euo pipefail
here=$(dirname "$(realpath "$0")")
work=$(mktemp -d "${TMPDIR:-/tmp}/zip-optimizer.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
cp -R "$here/../complete-mir/." "$work/"
cat "$here/extract.py" "$here/origins.py" >>"$work/instrument.py"
cp "$here/origins.terms.gz" "$here/source.terms.gz" "$here/rewrite.terms.gz" "$work/"
gzip -n -c "$here/mentioned.txt" >"$work/mentioned.txt.gz"
sed -i 's/table.log decompress.s;do/table.log decompress.s source.terms rewrite.terms mentioned.txt origins.terms;do/' "$work/reproduce.sh"
grep -q 'source.terms rewrite.terms mentioned.txt origins.terms;do' "$work/reproduce.sh"
bash "$work/reproduce.sh" "$1"
