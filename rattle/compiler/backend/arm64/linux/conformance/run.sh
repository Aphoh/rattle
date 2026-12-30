#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
#
# Runs the probe on AArch64 and on x86-64, judges both, and writes the report. All the work is on
# other machines. This machine only passes files between them.
#
# X86     a command that starts bash on the x86-64 machine and reads its input from here
# TREE    the folder of this repository on the x86-64 machine, which has `python3`, `gcc` and `lake`
# ARM     a command that starts bash on the AArch64 machine, in the same way
# KERNEL  instead of ARM: an AArch64 kernel image on the x86-64 machine. `emulate.sh` then runs the
#         probe in an emulated machine there, with its BUSYBOX, A64_CC, QEMU, CPU and USER_ID.
# OUT     a folder on this machine for the report (default: a new one)
#
# Examples:
#   ARM='ssh ARM_HOST bash' X86='ssh X86_HOST bash' TREE=/path/to/rattle sh run.sh
#   KERNEL=/path/to/vmlinuz BUSYBOX=/path/to/busybox X86='ssh X86_HOST bash' TREE=/path/to/rattle sh run.sh
set -eu

: "${X86:?}" "${TREE:?}"
[ -n "${KERNEL-}" ] || : "${ARM:?}"
out=${OUT:-$(mktemp -d)}
work=/tmp/conformance
here=$TREE/rattle/compiler/backend/arm64/linux/conformance
mkdir -p "$out"

compile='gcc -O1 -Wall -Wno-unused-function -o probe probe.c && ulimit -s 8192 && timeout 300 ./probe'

# Runs a line of shell on a machine. The line goes to the input of bash, because `ssh` joins its
# arguments, and a second shell would split them again.
on() { printf 'set -e\n{ %s\n} < /dev/null\n' "$2" | $1; }

on "$X86" "rm -rf $work && mkdir -p $work && cd $here && python3 -B gen.py $work && cp probe.c cases*.h $work/"

if [ -n "${KERNEL-}" ]; then
  on "$X86" "BUSYBOX='${BUSYBOX-}' A64_CC='${A64_CC-}' QEMU='${QEMU-}' CPU='${CPU-}' USER_ID='${USER_ID-}' \
    sh $here/emulate.sh '$KERNEL' $work/emulated > /dev/null && cp $work/emulated/raw-a64.jsonl $work/"
  on "$X86" "cat $work/emulated/guest.txt" > "$out/guest.txt"
  on "$X86" "cat $work/raw-a64.jsonl" > "$out/raw-a64.jsonl"
else
  on "$X86" "tar -C $work -cf - probe.c cases.h cases_events.h cases_system.h gen.h" > "$out/probe.tar"
  { echo "rm -rf $work && mkdir -p $work && base64 -d <<'END' | tar -C $work -xf -"
    base64 < "$out/probe.tar"
    echo END; } | $ARM
  on "$ARM" "cd $work && $compile raw-a64.jsonl"
  on "$ARM" "cat $work/raw-a64.jsonl" > "$out/raw-a64.jsonl"
  { echo "base64 -d > $work/raw-a64.jsonl <<'END'"
    base64 < "$out/raw-a64.jsonl"
    echo END; } | $X86
fi
on "$X86" "cd $work && $compile raw-x64.jsonl"

on "$X86" "cd $here && python3 -B compare.py prepare a64 $work/raw-a64.jsonl $work/calls-a64.jsonl \
  && python3 -B compare.py prepare x64 $work/raw-x64.jsonl $work/calls-x64.jsonl"
on "$X86" "cd $TREE/x86-model/x86-user/lean && lake build X86User > $work/lake.log \
  && for t in a64 x64; do lake env lean --run $here/Judge.lean $work/calls-\$t.jsonl $work/verdicts-\$t.jsonl \$t || exit 1; done"
on "$X86" "cd $here && python3 -B compare.py report $work/raw-a64.jsonl $work/verdicts-a64.jsonl \
  $work/raw-x64.jsonl $work/verdicts-x64.jsonl" > "$out/report.txt"
echo "$out/report.txt"
