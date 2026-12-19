// SPDX-License-Identifier: Apache-2.0
// An independent AAPCS64 caller. These symbols are the ItemIds for math.rt.
// Unlike a round trip between two generated functions, this also catches
// matching mistakes on both sides of the call.
.section .note.GNU-stack,"",%progbits
.text
.global _start
.type _start,%function
_start:
    sub sp, sp, #32
    mov x19, sp
    mov x20, #77

    // math::negative(i8). Only the bottom byte of x0 belongs to the argument.
    mov x0, #0x1285
    bl __rt_3f3cea8b6618ef20
    cmn x0, #123
    b.ne .Lfail

    // math::pair(i64, u64) -> (i64, u64)
    mov x0, #-13
    mov x1, #5
    bl __rt_38a23b7bcf04e551
    cmn x0, #13
    b.ne .Lfail
    cmp x1, #38
    b.ne .Lfail

    // math::boundary: a 16-byte composite won't fit in x7 alone.
    stp x0, x1, [sp]
    mov x8, #20
    str x8, [sp, #16]
    mov x0, #1
    mov x1, #2
    mov x2, #3
    mov x3, #4
    mov x4, #5
    mov x5, #6
    mov x6, #7
    mov x7, #111
    bl __rt_3ffc221fbb6997ab
    cmp x0, #73
    b.ne .Lfail
    cmp sp, x19
    b.ne .Lfail
    cmp x20, #77
    b.ne .Lfail
    mov x0, #0
    b .Lexit
.Lfail:
    mov x0, #1
.Lexit:
    mov x8, #94
    svc #0
    brk #0
.size _start,.-_start
