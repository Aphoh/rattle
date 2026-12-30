#!/bin/bash
# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0

# run.sh EXAMPLE [aarch64 [header]]: runs the program that the example links, for x86-64 or for AArch64.
# On another processor, a program for AArch64 needs the emulator that `RATTLE_EMULATOR` names.
# With `header`, it only reads the processor from the header of the file.
set -euo pipefail

program=$TEST_TMPDIR/program
"$1" "$program" "${2:-x86_64}"

if [[ ${3:-} == header ]]; then
  machine=$(od -An -tu2 -j18 -N2 "$program" | tr -d ' ')
  [[ $machine == 183 ]] || { echo "the file is for processor $machine"; exit 1; }
  exit 0
fi

run=()
if [[ ${2:-} == aarch64 && $(uname -m) != aarch64 ]]; then
  [[ -n ${RATTLE_EMULATOR:-} ]] || { echo "not run: give --test_env=RATTLE_EMULATOR=..."; exit 1; }
  run=("$RATTLE_EMULATOR")
fi

status=0
output=$(${run[@]+"${run[@]}"} "$program") || status=$?
[[ $status == 42 && $output == ok ]] || { echo "it printed '$output', and exited with $status"; exit 1; }
