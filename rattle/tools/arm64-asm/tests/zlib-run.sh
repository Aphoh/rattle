#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Run the three unmodified programs on AArch64 Linux.
set -euo pipefail
cd "$(dirname "$0")"
[[ $(uname -m) == aarch64 ]]
echo "$(uname -sm) with $(getconf PAGESIZE)-byte pages"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

./round_trip 'Rattle zlib on AArch64'
./round_trip ''
env -i ./round_trip 'no environment'
echo "round_trip passed at levels 0 through 10"

: > "$work/empty"
printf 'Rattle zlib\n%.0s' {1..4096} > "$work/text"
head -c 65537 /dev/urandom > "$work/random"
for sample in empty text random; do
    expected=$(sha256sum < "$work/$sample")
    for level in {0..10}; do
        ./compress "$level" < "$work/$sample" > "$work/stream"
        ./decompress < "$work/stream" > "$work/back"
        if [[ $(sha256sum < "$work/back") != "$expected" ]]; then
            echo "mismatch at level $level for $sample" >&2
            exit 1
        fi
    done
    echo "$sample passed at levels 0 through 10 ($(wc -c < "$work/$sample") bytes)"
done

# A truncated stream must be rejected with exit status 2 and no output.
head -c -1 "$work/stream" > "$work/bad"
status=0
./decompress < "$work/bad" > "$work/back" || status=$?
[[ $status == 2 && ! -s $work/back ]]
echo "truncated stream rejected"

# Catch a broken argv implementation that just uses the default everywhere.
./compress 0 < "$work/text" > "$work/stored"
./compress 6 < "$work/text" > "$work/normal"
./compress < "$work/text" > "$work/default"
cmp "$work/default" "$work/normal"
[[ $(wc -c < "$work/stored") -gt $(wc -c < "$work/normal") ]]
echo "default level matched 6 and differed from 0"

# Closed descriptors should take the CLI's read/write failure paths.
status=0
./compress 6 <&- > "$work/back" || status=$?
[[ $status == 1 && ! -s $work/back ]]
status=0
./decompress < "$work/normal" >&- || status=$?
[[ $status == 1 ]]
echo "read and write errors returned 1"

# Optionally check streams supplied by the host and produce a return archive.
if [[ -d cases ]]; then
    mkdir "$work/streams"
    for input in cases/*.raw; do
        name=${input##*/}
        name=${name%.raw}
        ./decompress < "cases/$name.z" > "$work/back"
        [[ $(sha256sum < "$work/back") == "$(sha256sum < "$input")" ]]
        status=0
        ./decompress < "cases/$name.bad" > "$work/back" || status=$?
        [[ $status == 2 && ! -s $work/back ]]
        for level in {0..10}; do
            ./compress "$level" < "$input" > "$work/streams/$name.$level.z"
        done
        echo "Decoded $name and rejected its corrupt checksum"
    done
    tar czf streams.tar.gz -C "$work" streams
fi
