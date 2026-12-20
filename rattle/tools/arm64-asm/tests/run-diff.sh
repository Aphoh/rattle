#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Run the programs that diff.sh built on AArch64 Linux, and compare their
# output and exit status with the expected ones.
set -uo pipefail
cd "$(dirname "$0")"
[[ $(uname -m) == aarch64 ]] || { echo "not AArch64" >&2; exit 1; }
echo "AArch64 Linux with $(getconf PAGESIZE)-byte pages"
failed=0
for expected in *.expected; do
    name=${expected%.expected}
    if [[ -e $name.gvisor && $(uname -r) == *gvisor* ]]; then
        echo "$name: not run, since under gVisor $(cat "$name.gvisor")"
        continue
    fi
    variables=()
    [[ -e $name.variables ]] && read -ra variables < "$name.variables"
    stdin=/dev/null
    [[ -e $name.stdin ]] && stdin=$name.stdin
    if [[ -e $name.scratch ]]; then
        scratch=$(mktemp -d)
        (cd "$scratch" && exec env "${variables[@]}" "$OLDPWD/$name" "$scratch") < "$stdin" > "$name.actual" 2> /dev/null
    elif [[ -e $name.ulimit ]]; then
        (ulimit -s "$(cat "$name.ulimit")" && exec env "${variables[@]}" "./$name") < "$stdin" > "$name.actual" 2> /dev/null
    else
        env "${variables[@]}" "./$name" < "$stdin" > "$name.actual" 2> /dev/null
    fi
    status=$?
    [[ -e $name.scratch ]] && rm -rf "$scratch"
    want=$(cat "$name.status")
    # A panic is UDF, which raises SIGILL, and an overflow BRK, which raises
    # SIGTRAP on Linux. gVisor, which Modal uses, reports SIGILL for both.
    if [[ $want == trap ]] && ((status == 128 + 5 || status == 128 + 4)); then
        want=$status
    elif [[ $want == overflow ]] && ((status == 128 + 5 || status == 128 + 4)); then
        want=$status
    fi
    if [[ $status != "$want" ]]; then
        echo "$name: exit status $status, expected $want"
        failed=1
    elif ! cmp -s "$expected" "$name.actual"; then
        echo "$name: output differs from the expected output"
        diff "$expected" "$name.actual" | head -n 20
        failed=1
    else
        echo "$name passed ($(wc -l < "$expected") lines, status $status)"
    fi
done
exit $failed
