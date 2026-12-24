#!/bin/bash
# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0

# run.sh EXAMPLE [aarch64]: runs the program that the example links, for x86-64 or for AArch64.
# On another processor, a program for AArch64 needs `qemu-aarch64-static` on PATH. Without it, the
# test only reads the processor from the file's header.
set -euo pipefail

program=$TEST_TMPDIR/program
"$1" "$program" "${2:-x86_64}"

run=()
if [[ ${2:-} == aarch64 && $(uname -m) != aarch64 ]]; then
  machine=$(od -An -tu2 -j18 -N2 "$program" | tr -d ' ')
  [[ $machine == 183 ]] || { echo "the file is for processor $machine"; exit 1; }
  if ! qemu=$(command -v qemu-aarch64-static); then
    echo "linked, but not run: qemu-aarch64-static is not on PATH"
    exit 0
  fi
  run=("$qemu")
fi

status=0
output=$("${run[@]}" "$program") || status=$?
[[ $status == 42 && $output == ok ]] || { echo "it printed '$output', and exited with $status"; exit 1; }
