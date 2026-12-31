#!/bin/bash
# SPDX-License-Identifier: Apache-2.0

# run.sh PROGRAM REFUSE: PROGRAM must say the same of its files where Linux refuses `statx`.
set -euo pipefail

program=$(realpath "$1") refuse=$(realpath "$2")
cd "$TEST_TMPDIR"

mkdir prepared prepared/sub work
echo -n abc > prepared/file
ln prepared/file prepared/hard
ln -s file prepared/link
touch -m -d '2001-02-03 04:05:06.75' prepared/file
# A time of access after each run, so that no run changes it.
touch -h -a -d '2065-01-02 03:04:05.25' prepared prepared/sub prepared/file prepared/link

"$program" > answered
grep -q '^open: ' answered

# ENOSYS and EPERM
for error in 38 1; do
  mkdir work
  "$refuse" $error "$program" > refused
  diff answered refused
done
