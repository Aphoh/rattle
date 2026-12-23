#!/bin/bash
# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0

# caches.sh FOLDER [OPTION...]: lists, in order, the caches that `bazel build OPTION... //FOLDER` left as it
# proved that program. With options it asks Bazel for the crates, since they can choose what an alias means.

set -euo pipefail
cd "$(dirname "$0")/../.."
source bootstrap/steps.sh
bin=$(realpath "${BIN:-bazel-bin}")

# built CRATE OPTION...: as `crates` does, but it follows the aliases.
built() {
  bazel cquery "${@:2}" "kind('^(_library|_binary|alias) ', deps(//$1))" --output=graph --nograph:factored 2> /dev/null |
    sed -En 's|^ *"//([^" ]*) [^"]*" -> "//([^" ]*) .*|\2 \1|p' | grep -v '\.tests' | tsort |
    while read -r crate; do
      # A label is short if its name is its folder's.
      [ "${crate#*:}" = "$(name "${crate%:*}")" ] && echo "${crate%:*}" || echo "$crate"
    done
}

ls -d "$bin"/bazel/checked_linux_logic "$bin"/compiler/*logic 2> /dev/null || :
list=$([ $# = 1 ] && crates "$1" || built "$@")
[ "$list" ] || { echo "error: no crates of $1" >&2; exit 1; }
for crate in $list; do
  own=$bin/${crate%:*}/$(name "$crate")
  # A verdict type checks its own part of each crate of the library.
  for step in contracts theorem $([[ $crate = library/* ]] || echo typing) verdict; do
    [ ! -d "$own.$step.cache" ] || echo "$own.$step.cache"
  done
done
