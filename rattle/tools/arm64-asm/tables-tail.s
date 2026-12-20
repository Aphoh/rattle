// The table runtime's two hand-written routines, after `compiler/backend/abi/tables/src/stubs.rt`.
// Offsets are those of `recipes::format`.

// From a laid-out type in x0 and a value's address in x1, to the value's variant in x0.
.balign 4
.globl __rt_table_254
.hidden __rt_table_254
.type __rt_table_254,%function
__rt_table_254:
    mov x3,x0
    ldrb w6,[x3,#-13]
    and x6,x6,#4
    cbnz x6,0f
    mov x0,#0
    ret
0:  ldur x7,[x3,#-24]
    add x1,x1,x7
    ldurb w4,[x3,#-15]
    cmp x4,#8
    b.ne 1f
    ldr x1,[x1]
    mov x5,#-1
    b 5f
1:  cmp x4,#1
    b.ne 2f
    ldrb w1,[x1]
    mov x5,#0xff
    b 5f
2:  cmp x4,#4
    b.ne 3f
    ldr w1,[x1]
    mov x5,#0xffffffff
    b 5f
3:  cmp x4,#2
    b.ne 4f
    ldrh w1,[x1]
    mov x5,#0xffff
    b 5f
4:  mov x1,#0
    mov x5,#0
5:  ldurb w6,[x3,#-13]
    tst w6,#8
    b.eq 6f
    // An explicit discriminant: the runtime's `find_variant` takes the same four words.
    mov x0,x3
    mov x3,x4
    b __rt_table_4
6:  ldurh w6,[x3,#-10]
    sub x3,x3,x6,lsl #3
    ldur x7,[x3,#-48]
    sub x1,x1,x7
    and x1,x1,x5
    ldurh w2,[x3,#-56]
    add x2,x2,x1
    ldurh w6,[x3,#-52]
    ldurh w4,[x3,#-54]
    cmp x1,x4
    csel x0,x2,x6,lo
    ret
.size __rt_table_254,.-__rt_table_254

// Takes a laid-out type in x0, a value's address in x1 and a variant in x2.
.balign 4
.globl __rt_table_255
.hidden __rt_table_255
.type __rt_table_255,%function
__rt_table_255:
    mov x3,x0
    ldurb w4,[x3,#-15]
    cbnz x4,0f
5:  ret
0:  ldur x7,[x3,#-24]
    add x1,x1,x7
    ldurb w6,[x3,#-13]
    tst w6,#8
    b.eq 6f
    // An explicit discriminant is in the recipe.
    ldr x6,[x3]
    cbnz x6,7f
    ldr x7,[x3,#8]
    sub x3,x3,x7
    b 8f
7:  mov x3,#0xffffffffffff
    and x3,x3,x6
8:  mov x6,x2
    ldrh w5,[x3,#16]
    cmp x5,#2
    b.lo 9f
    add x2,x2,x2
    add x2,x2,x3
    ldrh w6,[x2,#20]
    add x6,x6,x6
    add x3,x3,x6
    ldrh w6,[x3,#2]
    add x6,x6,x6
    add x3,x3,x6
    ldur x6,[x3,#4]
    b 9f
6:  ldurh w6,[x3,#-10]
    sub x3,x3,x6,lsl #3
    ldurh w6,[x3,#-52]
    cmp x2,x6
    b.eq 5b
    ldurh w6,[x3,#-56]
    sub x2,x2,x6
    ldurh w6,[x3,#-54]
    cmp x2,x6
    b.hs 5b
    ldur x6,[x3,#-48]
    add x6,x6,x2
    // The tag is in x6.
9:  cmp x4,#8
    b.ne 1f
    str x6,[x1]
    ret
1:  cmp x4,#1
    b.ne 2f
    strb w6,[x1]
    ret
2:  cmp x4,#4
    b.ne 3f
    str w6,[x1]
    ret
3:  cmp x4,#2
    b.ne 4f
    strh w6,[x1]
    ret
4:  ret
.size __rt_table_255,.-__rt_table_255

// Where the runtime goes when a table can't be built or has no room.
.text
.balign 4
.globl __rt_table_overflow
.hidden __rt_table_overflow
.type __rt_table_overflow,%function
__rt_table_overflow:
    brk #0
.size __rt_table_overflow,.-__rt_table_overflow
