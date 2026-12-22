#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
prepare_only=0
if [[ ${1:-} == --prepare-only ]]; then prepare_only=1; shift; fi
test "$#" = 4
archive=$(realpath "$1")
baseline=$(realpath "$2")
table=$(realpath "$3")
bits=$(realpath "$4")
bundle=$(cd "$(dirname "$0")" && pwd)
(cd "$bundle" && sha256sum -c --quiet SHA256SUMS)
printf '%s  %s\n' \
    116a4eb12c45e680341c240cea192fc0b82aff2d7ecd0b5debcae561a4ef65c1 "$archive" \
    3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866 "$baseline" \
    8d42c1048e677ea73125c1f9fb651c09987483695353dc6584c6fb9ddec1b169 "$table" \
    ea226b358bb92b8025d5a6a2781e7b566606c634f97e8facd2a1ed3aa3646d74 "$bits" | sha256sum -c
work=$(mktemp -d "${TMPDIR:-/tmp}/grace-perturbation.XXXXXXXX")
printf 'Replay directory %s\n' "$work"
tar -xzf "$bundle/checker.tgz" -C "$work"
tar -xzf "$bundle/baseline-delta.tgz" -C "$work"
python3 -B "$bundle/prepare-snapshot.py" "$bundle" "$bundle/.." "$work"
if [[ $prepare_only == 1 ]]; then exit 0; fi
printf '%s  %s\n' \
    d0c5009a2caf3a12c0257a93821281ee17e197efe77560d6b2658cbfbcccb6fe "$(command -v antt)" \
    7709d3742e266f46716e9cf932f2281bdfcc743c7c82d41d82c4ab55b2328a17 "$(command -v antt-core)" | sha256sum -c
mkdir "$work/source"
tar -xzf "$archive" --exclude='._*' --strip-components=1 -C "$work/source"
sh "$work/zip-grace/replay.sh" --prepare-only "$work/source" "$baseline"
ANTT_CACHE_DIR="$work/table-cache" sh "$work/checker/replay.sh" "$work/source" "$table" 2>&1 | tee "$work/table.replay.log"
ANTT_CACHE_DIR="$work/bits-cache" sh "$work/checker/replay.sh" --fill-last "$work/source" "$bits" 2>&1 | tee "$work/fill-last.replay.log"
