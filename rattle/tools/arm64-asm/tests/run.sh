#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Run this with the executables from link.sh on AArch64 Linux.
set -euo pipefail
cd "$(dirname "$0")"
[[ $(uname -m) == aarch64 ]]
echo "AArch64 Linux with $(getconf PAGESIZE)-byte pages"
check_output() {
    local actual
    actual=$("./$1")
    [[ $actual == "$2" ]] || { echo "$1 returned $actual" >&2; exit 1; }
    echo "$1 passed"
}
check_output hello 'Hello, world!'
for exe in static pie archive far whole-app; do
    check_output "$exe" linked
done
check_output caller ''
check_output large ''
./whole
./whole switch
echo "whole passed both indirect calls"
status=0
./arith || status=$?
[[ $status == 42 ]]
echo "arith returned 42"

# Independent oracle for all states of the one-wave KV fixture.
expected=
for ((s=0; s<64; ++s)); do
    drained=$(( (s & 12) == 12 ))
    copy=$(( !(s & 16) || drained ))
    release=$(( drained && (s & 35) == 35 ))
    expected+=$((copy + 2 * release))
done
check_output kv "$expected"
echo "All 64 KV states passed"
