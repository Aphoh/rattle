// SPDX-License-Identifier: Apache-2.0
// Freestanding Linux process entry and leaf routines for --whole.
// Calls to these helpers use private scratch registers, not the C ABI.
.arch armv8.1-a+lse
.section .note.GNU-stack,"",%progbits
.bss
.balign 8
.globl __rt_bounds
.hidden __rt_bounds
.type __rt_bounds,%object
__rt_bounds:
    .zero 48
.size __rt_bounds,.-__rt_bounds

.text
.macro function name
    .balign 4
    .globl \name
    .hidden \name
    .type \name,%function
\name:
    .cfi_startproc
.endm
.macro end name
    .cfi_endproc
    .size \name,.-\name
.endm

// Linux supplies argc, argv, NULL, envp, NULL, then auxv. The Rattle
// library expects six bounds, including the ends of both string ranges.
// A C program's own `_start` takes precedence, and calls `main`.
    .balign 4
    .weak _start
    .hidden _start
    .type _start,%function
_start:
    .cfi_startproc
    .cfi_undefined 30
    mov x29,xzr
    mov x30,xzr
    ldr x10,[sp]
    add x11,sp,#8
    add x12,x11,x10,lsl #3
    add x12,x12,#8
    bl __rt_arguments
    bl __rt_main
    and x0,x0,#255
    mov x8,#94
    svc #0
    brk #0
end _start

function main
    stp x29,x30,[sp,#-16]!
    .cfi_def_cfa_offset 16
    .cfi_offset 29,-16
    .cfi_offset 30,-8
    mov x29,sp
    mov x10,x0
    mov x11,x1
    mov x12,x2
    bl __rt_arguments
    bl __rt_main
    and x0,x0,#255
    ldp x29,x30,[sp],#16
    .cfi_restore 29
    .cfi_restore 30
    .cfi_def_cfa_offset 0
    ret
end main

// Records argc in x10, argv in x11 and envp in x12.
function __rt_arguments
    adrp x9,__rt_bounds
    add x9,x9,:lo12:__rt_bounds
    stp x11,x12,[x9,#24]
    cbnz x10,.Largs
    // On kernels that allow argc == 0, the empty argument string
    // range starts at envp[0]. Use a valid empty range if both are empty.
    ldr x14,[x12]
    cmp x14,#0
    csel x14,x14,x11,ne
    stp x14,x14,[x9]
    b .Lenv
.Largs:
    ldr x13,[x11]
    str x13,[x9]
    ldr x14,[x12,#-16]
.Llast_arg:
    ldrb w15,[x14],#1
    cbnz w15,.Llast_arg
    str x14,[x9,#8]
.Lenv:
    ldr x15,[x12],#8
    cbz x15,.Lend_env
    mov x14,x15
    b .Lenv
.Lend_env:
    str x12,[x9,#40]
    ldr x15,[x9,#32]
    ldr x15,[x15]
    cbz x15,.Lready
.Llast_env:
    ldrb w15,[x14],#1
    cbnz w15,.Llast_env
.Lready:
    str x14,[x9,#16]
    ret
end __rt_arguments

// Rattle's mapping primitives return null on an error. Linux rounds
// lengths to its own page size. No 4 KiB page arithmetic is needed.
function __rt_map
    mov x0,xzr
    mov x1,x9
    mov x2,#3
    mov x3,#0x22
    mov x4,#-1
    mov x5,xzr
    mov x8,#222
    svc #0
    cmp x0,#0
    csel x9,x0,xzr,ge
    ret
end __rt_map

function __rt_remap
    mov x0,x9
    mov x1,x10
    mov x2,x11
    mov x3,#1
    mov x8,#216
    svc #0
    cmp x0,#0
    csel x9,x0,xzr,ge
    ret
end __rt_remap

function __rt_unmap
    mov x0,x9
    mov x1,x10
    mov x8,#215
    svc #0
    cbnz x0,1f
    ret
1:  brk #0
end __rt_unmap

// The standard library's lock paths use private futexes even in programs
// that never spawn a thread. Match the runtime's wake count and timeout.
function __rt_wake
    mov x0,x9
    mov x1,#129
    mov w2,#0x7fffffff
    cmp w10,w2
    csel w2,w10,w2,ls
    mov x8,#98
    svc #0
    ret
end __rt_wake

function __rt_wait
    mov x3,xzr
    mov x0,x9
    mov x1,#128
    mov w2,w10
    mov x8,#98
    svc #0
    ret
end __rt_wait

function __rt_timed_wait
    cbnz x11,1f
    mov x8,#124
    svc #0
    ret
1:  movz x12,#0xca00
    movk x12,#0x3b9a,lsl #16
    udiv x13,x11,x12
    msub x14,x13,x12,x11
    stp x13,x14,[sp,#-16]!
    .cfi_adjust_cfa_offset 16
    mov x3,sp
    mov x0,x9
    mov x1,#128
    mov w2,w10
    mov x8,#98
    svc #0
    add sp,sp,#16
    .cfi_adjust_cfa_offset -16
    ret
end __rt_timed_wait

// x12 = destination, x13 = source (or fill byte), x14 = byte count.
// Copies preserve incoming register arguments, including x8.
function __rt_move
    sub x15,x12,x13
    cmp x15,x14
    b.hs __rt_copy
1:  sub x14,x14,#1
    ldrb w15,[x13,x14]
    strb w15,[x12,x14]
    cbnz x14,1b
    ret
end __rt_move

// The source of a repeat grows during the copy. Only use wide transfers
// when the repeated element is at least that wide.
function __rt_repeat
    sub x15,x12,x13
    cmp x15,#16
    b.hs __rt_copy
    cmp x15,#1
    b.ne .Lbytes
    ldrb w13,[x13]
    b __rt_fill
end __rt_repeat

function __rt_copy
    cmp x14,#16
    b.lo .Lbytes
1:  ldp x16,x17,[x13],#16
    stp x16,x17,[x12],#16
    sub x14,x14,#16
    cmp x14,#16
    b.hs 1b
.Lbytes:
    cbz x14,2f
1:  ldrb w15,[x13],#1
    strb w15,[x12],#1
    subs x14,x14,#1
    b.ne 1b
2:  ret
end __rt_copy

function __rt_fill
    dup v0.16b,w13
    cmp x14,#16
    b.lo 2f
1:  str q0,[x12],#16
    sub x14,x14,#16
    cmp x14,#16
    b.hs 1b
2:  cbz x14,4f
3:  strb w13,[x12],#1
    subs x14,x14,#1
    b.ne 3b
4:  ret
end __rt_fill

function __rt_compare
    mov x9,xzr
    cbz x14,3f
1:  ldrb w15,[x12],#1
    ldrb w16,[x13],#1
    cmp w15,w16
    b.ne 2f
    subs x14,x14,#1
    b.ne 1b
    ret
2:  cset x9,hi
    csinv x9,x9,xzr,hs
3:  ret
end __rt_compare
