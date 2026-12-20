#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
export LC_ALL=C
tests=$(cd "$(dirname "$0")" && pwd)
driver=$tests/../arm64
prefix=${CROSS_COMPILE-aarch64-linux-gnu-}
cd "$tests/../../../build/arm64-test"

reject() {
    local pattern=$1
    shift
    if "$@" > diagnostic 2>&1; then
        echo "unexpected success: $*" >&2
        exit 1
    fi
    grep -Eq "$pattern" diagnostic || { cat diagnostic >&2; exit 1; }
}

"$driver" -S -o large.s large.rtb
grep -q 'add x15,sp,x15' large.s
for name in large hello kv arith; do
    "$driver" -o "$name" "$name.rtb"
done
"$driver" -c -o math.o math.rtb
"$driver" -c -o app.o app.rtb
"$driver" -o static app.o math.o
"$driver" --pie -o pie app.o math.o
"${prefix}ar" rcs libmath.a math.o
"$driver" -o archive app.rtb libmath.a
"${prefix}as" --fatal-warnings -o caller.o "$tests/caller.s"
"$driver" -o caller caller.o math.o

# Place the library outside BL's signed 26-bit instruction range. ld
# must provide veneers for the call relocations.
"${prefix}objcopy" --rename-section .text=.far math.o far.o
"${prefix}ld" -static -z max-page-size=65536 -z separate-code -z noexecstack \
    --section-start=.far=0x10000000 -o far app.o far.o
"${prefix}objdump" -d far > far.dis
grep -q '_veneer' far.dis

# An ADRP cannot span 8 GiB. Require an error instead of a truncated offset.
"${prefix}objcopy" --rename-section .rodata=.distant app.o distant.o
reject 'relocation truncated.*ADR_PREL_PG_HI21' "${prefix}ld" -static \
    --section-start=.distant=0x200000000 -o overflow distant.o math.o

source "$tests/layout.sh"
read_elf -h app.o > header
grep -q 'REL (Relocatable file)' header
grep -q AArch64 header
read_elf -r app.o > calls
for kind in CALL26 ADR_PREL_PG_HI21 ADD_ABS_LO12_NC; do
    grep -q "R_AARCH64_$kind" calls
done
read_elf -s app.o > symbols
grep -Eq 'UND +__rt_' symbols
read_elf -s math.o > exports
grep -Eq 'FUNC +GLOBAL +HIDDEN +[0-9]+ __rt_' exports
read_elf -S math.o > sections
for section in .eh_frame .debug_line .rodata .data.rel.ro .note.GNU-stack; do
    grep -Fq "$section " sections
done
grep -Eq '\.bss +NOBITS +[[:xdigit:]]+ +[[:xdigit:]]+ +0*8 ' sections
grep -Eq '\.data +PROGBITS +[[:xdigit:]]+ +[[:xdigit:]]+ +0*8 ' sections
read_elf -r math.o > data
grep -A2 "Relocation section '.rela.data.rel.ro'" data | grep -q R_AARCH64_ABS64
read_elf -r static > resolved
grep -q 'no relocations' resolved
read_elf -r pie > dynamic
grep -q R_AARCH64_RELATIVE dynamic
read_elf -l pie > segments
grep -q GNU_RELRO segments
read_elf -d pie > tags
if grep -Eq 'TEXTREL|NEEDED' tags; then exit 1; fi
read_elf --debug-dump=frames math.o > frames
grep -q DW_CFA_def_cfa_register frames

# Functional tests in a single thread cannot distinguish a relaxed memory
# access from one with the requested ordering. Check the instructions too.
"${prefix}objdump" -d app.o math.o > atomics.dis
for op in ldar stlr ldaddal casal swpalb casalb ldaddalb; do
    grep -qw "$op" atomics.dis
done

reject 'undefined reference|isn.t defined' "$driver" -o missing app.o
reject 'multiple definition' "$driver" -o duplicate app.o math.o math.o
reject 'unsupported scalar Int\(U128\)' "$driver" -c -o wide.o wide.rtb
printf bad > damaged.rtb
reject 'damaged' "$driver" -c -o damaged.o damaged.rtb
reject 'missing main' "$driver" --whole -o missing math.rtb
# Only the first crate's main counts, so a second program's std is a duplicate.
reject 'duplicate definition' "$driver" --whole -o duplicate hello.rtb arith.rtb
reject 'usage:' "$driver" --whole -o wrong app.rtb math.c
reject 'usage:' "$driver" --whole --pie -o wrong app.rtb

# Exercise the optimizing path independently of the zlib examples.
library=(core.rtb os.rtb access.rtb heap.rtb global.rtb alloc.rtb std.rtb)
"$driver" --whole -o whole whole.rtb "${library[@]}"
"$driver" --whole -S -o whole.s whole.rtb "${library[@]}"
grep -q '^blr x16' whole.s
"$driver" --whole -c -o whole-app.o app.rtb math.rtb "${library[@]}"
read_elf -h whole-app.o > header
grep -q 'REL (Relocatable file)' header
"${prefix}as" --fatal-warnings -o runtime.o "$tests/../runtime.s"
"$driver" -o whole-app runtime.o whole-app.o
"${prefix}objdump" -d whole > whole.dis
grep -Eq 'blr[[:space:]]+x16' whole.dis

check_layout pie DYN
for exe in static archive caller far large hello arith kv whole whole-app; do
    check_layout "$exe" EXEC
done
cp "$tests/run.sh" .
echo "ARM64 object and link checks passed"
