#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Run the programs that diff.sh built on AArch64 Linux, and compare their
# output and exit status with the MIR interpreter's.
set -uo pipefail
cd "$(dirname "$0")"
[[ $(uname -m) == aarch64 ]] || { echo "not AArch64" >&2; exit 1; }
echo "AArch64 Linux with $(getconf PAGESIZE)-byte pages"
failed=0
for expected in *.expected; do
    name=${expected%.expected}
    "./$name" > "$name.actual" 2> /dev/null
    status=$?
    want=$(cat "$name.status")
    # BRK raises SIGTRAP on Linux. gVisor, which Modal uses, reports SIGILL.
    if [[ $want == trap ]] && ((status == 128 + 5 || status == 128 + 4)); then
        want=$status
    fi
    if [[ $status != "$want" ]]; then
        echo "$name: exit status $status, expected $want"
        failed=1
    elif ! cmp -s "$expected" "$name.actual"; then
        echo "$name: output differs from the MIR interpreter"
        diff "$expected" "$name.actual" | head -n 20
        failed=1
    else
        echo "$name passed ($(wc -l < "$expected") lines, status $status)"
    fi
done
exit $failed
