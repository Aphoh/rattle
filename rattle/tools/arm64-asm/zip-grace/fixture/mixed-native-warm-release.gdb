set pagination off
set confirm off
set disable-randomization off
break *0x41b28c
commands
silent
set $table = *(unsigned long*)($sp+3120)
set $segment = $table & 0xffffffffffe00000
set $shift = *(unsigned long*)($segment+24)
set $page = $segment + ((($table-$segment)>>$shift)<<7) + 128
set $cache = *(unsigned long*)0x47f008
printf "release table=%#lx table_offset=%#lx page_offset=%#lx shift=%ld cache=%#lx cache_owner=%ld\n", $table,$table-$segment,$page-$segment,$shift,$cache,*(unsigned long*)($cache+1880)
printf "page owner=%#lx head=%#lx used=%ld flag=%d remote=%#lx next=%#lx prev=%#lx\n", *(unsigned long*)($page+64),*(unsigned long*)($page+16),*(unsigned long*)($page+24),*(unsigned char*)($page+112),*(unsigned long*)($page+72),*(unsigned long*)($page),*(unsigned long*)($page+8)
printf "footer count=%ld cursor=%ld end=%ld output_offset=%#lx dynamic=%#lx\n", *(unsigned long*)($sp+624),*(unsigned long*)($sp+632),*(unsigned long*)($sp+640),*(unsigned long*)($sp+72)-$segment,*(unsigned long*)($sp+3128)
continue
end
break *0x41cc28
commands
silent
printf "retire cache=%#lx page=%#lx caller=%#lx flags=%d remote=%#lx next=%#lx prev=%#lx used=%ld head=%#lx\n", $x0,$x1,$x30,*(unsigned char*)($x1+112),*(unsigned long*)($x1+72),*(unsigned long*)($x1),*(unsigned long*)($x1+8),*(unsigned long*)($x1+24),*(unsigned long*)($x1+16)
continue
end
break *0x41b74c
commands
silent
printf "fixed cleanup join reached at pc=%#lx page_used=%ld\n", $pc,*(unsigned long*)($page+24)
continue
end
break *0x412c84
commands
silent
printf "successful stdout drain reached pc=%#lx\n", $pc
continue
end
run </proof-output/warm-release-input.zlib > /proof-output/warm-release-output
