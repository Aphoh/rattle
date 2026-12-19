#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Shared by the separate-object and whole-program link tests.
read_elf() {
    "${prefix}readelf" -W "$@"
}

# Validate page-rounded load maps too. Congruent file offsets alone do
# not prevent two differently protected segments from sharing a page.
check_layout() {
    local file=$1 kind=$2 page end executable entry
    local tag offset addr physical filesz memsz rest
    read_elf -h "$file" > header
    grep -Eq "Type: +$kind " header
    grep -q 'Machine:.*AArch64' header
    entry=$(awk '/Entry point address:/ {print $4}' header)
    read_elf -l "$file" > segments
    grep -Eq '^ +GNU_STACK .* RW +0x' segments
    for page in 4096 16384 65536; do
        end=0
        executable=0
        while read -r tag offset addr physical filesz memsz rest; do
            [[ $tag == LOAD ]] || continue
            [[ $rest == *' 0x10000' && $rest != *W*E* ]]
            ((filesz <= memsz && (offset - addr) % page == 0))
            ((addr / page >= end))
            end=$(((addr + memsz + page - 1) / page))
            if [[ $rest == *E* ]] && ((addr <= entry && entry < addr + filesz)); then
                executable=1
            fi
        done < segments
        ((executable))
    done
    echo "$file passed load-map checks at 4, 16 and 64 KiB"
}
