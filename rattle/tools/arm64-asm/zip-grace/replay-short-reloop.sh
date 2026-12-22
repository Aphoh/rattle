#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
set -eu

if [ "$#" -ne 2 ]; then
    echo "usage: $0 PREPARED_PR30_SOURCE DECOMPRESS_ELF" >&2
    exit 2
fi
bundle=$(CDPATH='' cd "$(dirname "$0")" && pwd)
source=$(realpath "$1")
elf=$(realpath "$2")
archive="$bundle/fixture/short-refill-checker.tgz"
printf '%s  %s\n' 892ca5e4009f36e2fa97f451100bf199ab9084eb70750ae226259612c958d63a "$archive" |
    sha256sum -c --status
work=$(mktemp -d "${CHECKER_TMPDIR:-$(dirname "$source")}/.rattle-short-reloop.XXXXXX")
trap 'rm -rf "$work"' EXIT
tar -xzf "$archive" -C "$work"
export RATTLE_SHORT_RELOOP="$bundle/fixture/DynamicShortReloop.antt"
python3 -B - "$work/checker/replay.sh" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text()
before = 'cd "$project"\n'
after = r'''cd "$project"
cp "$RATTLE_SHORT_RELOOP" src/DynamicShortReloop.antt
printf '\npub mod DynamicShortReloop\n' >> src/Lib.antt
printf '%s\n' 'from ZipGraceChecksumBlock.DynamicShortReloop use reaches_next_short_dynamic_root' >> src/CheckerAudit.antt
set -- "$@" --show ZipGraceChecksumBlock.DynamicShortReloop.reaches_next_short_dynamic_root
'''
if text.count(before) != 1:
    raise SystemExit("unexpected short checker project entry")
path.write_text(text.replace(before, after))
PY
sh "$work/checker/replay.sh" --fill-last-dynamic-symbols-root "$source" "$elf"
