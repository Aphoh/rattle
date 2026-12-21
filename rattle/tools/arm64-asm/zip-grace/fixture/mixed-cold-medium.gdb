set pagination off
set confirm off
set disable-randomization off
break *0x42d464
commands
silent
printf "medium mmap original=%#lx current=%#lx base=%#lx remainder=%#lx\n",$x22,$x23,$x9,$x9 & 0x1fffff
continue
end
break *0x42d5ec
commands
silent
printf "medium misalignment return original=%#lx result=%#lx\n",$x22,$x0
continue
end
break *0x42cd60
commands
silent
printf "medium segment returned=%#lx count=%ld stride=%#lx shift=%ld\n",$x0,$x22,$x23,*(unsigned long*)$sp
continue
end
break *0x42ce30
commands
silent
printf "metadata loop index=%ld segment=%#lx count=%ld stride=%#lx flag=%ld\n",$x19,$x20,$x22,$x23,$x24
continue
end
run < /proof-output/warm-release-input.zlib > /proof-output/mixed-cold-medium.out
