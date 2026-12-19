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

// The PT_TLS segment: its image, the image's size, the segment's size and
// its alignment. Thread locals start at tpidr_el0 plus 16, rounded up to
// that alignment, as AArch64's local-exec model has it.
.balign 8
.type __rt_tls,%object
__rt_tls:
    .zero 32
.size __rt_tls,.-__rt_tls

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
    bl __rt_main_tls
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
    b __rt_find_tls
end __rt_arguments

// Records PT_TLS in __rt_tls, from the auxiliary vector at x12.
function __rt_find_tls
    mov x13,xzr
    mov x14,xzr
1:  ldp x15,x11,[x12],#16
    cbz x15,2f
    cmp x15,#3
    csel x13,x11,x13,eq
    cmp x15,#5
    csel x14,x11,x14,eq
    b 1b
    // A static PIE is loaded at a bias, which PT_PHDR gives.
2:  adrp x9,__rt_tls
    add x9,x9,:lo12:__rt_tls
    mov x10,xzr
    mov x15,x13
    mov x11,x14
3:  cbz x11,4f
    ldr w12,[x15]
    cmp w12,#6
    b.ne 5f
    ldr x10,[x15,#16]
    sub x10,x13,x10
5:  add x15,x15,#56
    sub x11,x11,#1
    b 3b
4:  mov x15,x13
    mov x11,x14
6:  cbz x11,7f
    ldr w12,[x15]
    cmp w12,#7
    b.ne 8f
    ldr x12,[x15,#16]
    add x12,x12,x10
    str x12,[x9]
    ldr x12,[x15,#32]
    str x12,[x9,#8]
    ldr x12,[x15,#40]
    str x12,[x9,#16]
    ldr x12,[x15,#48]
    str x12,[x9,#24]
    ret
8:  add x15,x15,#56
    sub x11,x11,#1
    b 6b
7:  ret
end __rt_find_tls

// Gives in x10 the bytes of a thread's block from its thread pointer, in
// x11 the block's alignment, at least 16, and in x12 the thread locals'
// offset from the thread pointer.
function __rt_tls_size
    adrp x13,__rt_tls
    add x13,x13,:lo12:__rt_tls
    ldr x11,[x13,#24]
    mov x12,#16
    cmp x11,x12
    csel x11,x11,x12,hi
    sub x14,x11,#1
    add x12,x12,x14
    bic x12,x12,x14
    ldr x10,[x13,#16]
    add x10,x10,x12
    ret
end __rt_tls_size

// Copies the image to the thread locals of zeroed block x9, at offset x12.
function __rt_tls_fill
    adrp x13,__rt_tls
    add x13,x13,:lo12:__rt_tls
    ldp x13,x14,[x13]
    add x12,x9,x12
    cbz x14,2f
1:  ldrb w16,[x13],#1
    strb w16,[x12],#1
    subs x14,x14,#1
    b.ne 1b
2:  ret
end __rt_tls_fill

// Without C's startup, the main thread's block is mapped here.
function __rt_main_tls
    stp x29,x30,[sp,#-16]!
    .cfi_def_cfa_offset 16
    .cfi_offset 29,-16
    .cfi_offset 30,-8
    mov x29,sp
    bl __rt_tls_size
    add x9,x10,x11
    bl __rt_map
    cbz x9,1f
    sub x13,x11,#1
    add x9,x9,x13
    bic x9,x9,x13
    bl __rt_tls_fill
    msr tpidr_el0,x9
    ldp x29,x30,[sp],#16
    .cfi_restore 29
    .cfi_restore 30
    .cfi_def_cfa_offset 0
    ret
1:  brk #0
end __rt_main_tls

// Starts a thread that calls the function at x9 with the argument x10, on a
// stack of x11 bytes, or 8 MiB for 0. Gives in x9 whether Linux started it.
// The thread's region holds a guard, the stack and its thread locals. When
// the function returns, the thread unmaps its region using only registers,
// and exits.
function __rt_spawn
    stp x29,x30,[sp,#-48]!
    .cfi_def_cfa_offset 48
    .cfi_offset 29,-48
    .cfi_offset 30,-40
    mov x29,sp
    cbnz x11,1f
    mov x11,#0x800000
1:  add x11,x11,#15
    and x11,x11,#-16
    // A guard of 64 KiB is whole pages for any page size.
    add x11,x11,#0x10000
    stp x9,x10,[sp,#16]
    str x11,[sp,#32]
    bl __rt_tls_size
    ldr x13,[sp,#32]
    add x14,x13,x11
    add x14,x14,x10
    str x14,[sp,#40]
    mov x9,x14
    bl __rt_map
    cbz x9,.Lspawn_failed
    mov x15,x9
    mov x0,x15
    mov x1,#0x10000
    mov x2,xzr
    mov x8,#226
    svc #0
    ldr x13,[sp,#32]
    add x9,x15,x13
    sub x13,x11,#1
    add x9,x9,x13
    bic x9,x9,x13
    bl __rt_tls_fill
    ldp x16,x17,[sp,#16]
    ldr x14,[sp,#40]
    // CLONE_VM, FS, FILES, SIGHAND, THREAD, SYSVSEM and SETTLS.
    mov x0,#0x0f00
    movk x0,#0xd,lsl #16
    mov x1,x9
    mov x2,xzr
    mov x3,x9
    mov x4,xzr
    mov x8,#220
    svc #0
    cbz x0,.Lspawned
    tbnz x0,#63,.Lclone_failed
    mov x9,#1
    ldp x29,x30,[sp],#48
    .cfi_remember_state
    .cfi_restore 29
    .cfi_restore 30
    .cfi_def_cfa_offset 0
    ret
    .cfi_restore_state
.Lclone_failed:
    mov x0,x15
    mov x1,x14
    mov x8,#215
    svc #0
.Lspawn_failed:
    mov x9,xzr
    ldp x29,x30,[sp],#48
    .cfi_restore 29
    .cfi_restore 30
    .cfi_def_cfa_offset 0
    ret
.Lspawned:
    mov x29,xzr
    mov x30,xzr
    mov x19,x15
    mov x20,x14
    mov x0,x17
    blr x16
    mov x0,x19
    mov x1,x20
    mov x8,#215
    svc #0
    mov x0,xzr
    mov x8,#93
    svc #0
    brk #0
end __rt_spawn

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
