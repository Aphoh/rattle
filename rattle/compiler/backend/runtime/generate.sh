#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# Rewrites the two tables of src/processor.rt from the lists of specs/Processor.antt, which have one
# row to a line. The proofs of the runtime check all that it writes, so it isn't trusted.
set -euo pipefail
cd "$(dirname "$0")"

# fill CONSTANT LIST: replaces the rows of the source's constant with those of the specification's list.
fill() {
  local rows text
  rows=$(sed -n "/^$2 = \[\$/,/^]\$/p" specs/Processor.antt |
    sed -En 's/^ +\(([^)]*)\),.*/    (\1),/p' |
    sed -E 's/, ([A-Z][A-Za-z]*) ([0-9a-fx]+)\),$/, Arrangement::\1(\2)),/
      s/, ([A-Z][A-Za-z]*)\),$/, Arrangement::\1),/')
  [ "$rows" ] || { echo "specs/Processor.antt has no rows of $2" >&2; exit 1; }
  text=$(sed "/^const $1:/q" src/processor.rt
    echo "$rows"
    sed -n "/^const $1:/,\$p" src/processor.rt | sed -n '/^];$/,$p')
  echo "$text" > src/processor.rt
}

fill RENUMBERED renumbered
fill ARRANGEMENTS arrangements
