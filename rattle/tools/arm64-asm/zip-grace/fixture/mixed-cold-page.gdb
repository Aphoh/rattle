set pagination off
set confirm off
set disable-randomization off
break *0x42d0b8
commands
silent
printf "reset entry segment=%#lx page_delta=%#lx usable=%lu block_size=%lu bin=%lu\n",$x19,$x20-$x19,$x0,*(unsigned long*)$sp,$x23
continue
end
break *0x42d178
commands
silent
printf "reset done page_delta=%#lx size=%lu reserve=%lu bin=%lu\n",$x20-$x19,*(unsigned long*)($x20+88),*(unsigned long*)($x20+96),*(unsigned long*)($x20+104)
continue
end
break *0x426204
commands
silent
printf "attach returned page=%#lx bin=%lu size=%lu\n",$x0,$x24,$x25
continue
end
break *0x422588
commands
silent
printf "rt_f36 returned page=%#lx bin=%lu size=%lu used=%lu list=%#lx\n",$x0,*(unsigned long*)($x0+104),*(unsigned long*)($x0+88),*(unsigned long*)($x0+24),*(unsigned long*)($x0+16)
continue
end
run < /proof-output/warm-release-input.zlib > /proof-output/mixed-cold-page.out
