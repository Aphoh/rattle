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

// Each thread's runtime words, which `words` addresses. At 0, the limit that
// functions check, which x28 holds too; at 8 and 16 the limit and top of the
// thread's own stack; at 24 whether C started the thread; at 32 and 40 the
// thread's own limit and top while a call from C borrows a region; at 48 how
// many such calls haven't returned. A function whose frame would end below
// the limit stops the program with brk, as an overflow, before it writes the
// frame. Code that C calls, or that a call to C returns to, may be on a stack
// of C's own, where the limit is zero, which never stops one. Threads that C
// starts have only zeros. A thread that C started keeps its locals until its
// calls have returned, as a coroutine may finish its call from one of C's
// destructors.
// Without C the words are the 64 bytes below the thread pointer, so that
// .tbss holds only the program's thread locals. With C (__rt_hosted), libc
// owns that memory, and they are thread locals.
.ifdef __rt_hosted
.section .tbss,"awT",%nobits
.balign 8
__rt_words:
    .zero 64
.endif
.macro words reg
    mrs \reg,tpidr_el0
.ifdef __rt_hosted
    add \reg,\reg,#:tprel_hi12:__rt_words,lsl #12
    add \reg,\reg,#:tprel_lo12_nc:__rt_words
.else
    sub \reg,\reg,#64
.endif
.endm

// One more than the pthread key whose destructor ends threads that foreign
// code started, or 0 without C.
.bss
.balign 8
__rt_key:
    .zero 8

// The default stack's size, from __rt_stack_default, or 0 before it runs.
.balign 8
__rt_default_stack:
    .zero 8

// Two slots for thread regions of the default size, as on x86-64, which the
// shared proofs describe. Nothing fills them here, as a thread unmaps its own
// region, but __rt_map still empties them before it gives up.
.balign 8
.globl __rt_slots
.hidden __rt_slots
.type __rt_slots,%object
__rt_slots:
    .zero 16
.size __rt_slots,.-__rt_slots

// An address at or above the top of the main thread's stack.
.balign 8
__rt_stack_top:
    .zero 8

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
    bl __rt_stack_default
    ldr x10,[sp]
    add x11,sp,#8
    add x12,x11,x10,lsl #3
    add x12,x12,#8
    bl __rt_find_top
    bl __rt_arguments
    bl __rt_main_tls
    bl __rt_main_limit
    bl __rt_ignore_pipes
    bl __rt_main
    and x0,x0,#255
    mov x8,#94
    svc #0
    brk #0
end _start

function main
    stp x29,x30,[sp,#-48]!
    .cfi_def_cfa_offset 48
    .cfi_offset 29,-48
    .cfi_offset 30,-40
    mov x29,sp
    str x28,[sp,#32]
    .cfi_offset 28,-16
    stp x0,x1,[sp,#16]
    mov x10,x0
    mov x11,x1
    // The top is found from the variables that Linux gave, which follow the
    // arguments' list. C's constructors may have cleared `environ`, so main's
    // third argument may be null.
    add x12,x11,x10,lsl #3
    add x12,x12,#8
    bl __rt_find_top
    mov x12,x2
    bl __rt_copy_inputs
    bl __rt_arguments
    bl __rt_stack_default
    // The auxiliary vector follows the variables that Linux gave, after the
    // arguments' list, which libc leaves.
    ldp x10,x12,[sp,#16]
    add x12,x12,x10,lsl #3
    add x12,x12,#8
1:  ldr x15,[x12],#8
    cbnz x15,1b
    bl __rt_find_tls
    // Rattle's locals in threads that C started are dropped as they end.
    adrp x0,__rt_key
    add x0,x0,:lo12:__rt_key
    adrp x1,__rt_end_thread
    add x1,x1,:lo12:__rt_end_thread
    bl pthread_key_create
    adrp x9,__rt_key
    add x9,x9,:lo12:__rt_key
    ldr w10,[x9]
    add x10,x10,#1
    cmp w0,#0
    csel x10,x10,xzr,eq
    str x10,[x9]
    bl __rt_main_limit
    bl __rt_ignore_pipes
    bl __rt_main
    and x0,x0,#255
    ldr x28,[sp,#32]
    ldp x29,x30,[sp],#48
    .cfi_restore 28
    .cfi_restore 29
    .cfi_restore 30
    .cfi_def_cfa_offset 0
    ret
end main

// Keeps in __rt_stack_top an address at or above the top of the main
// thread's stack, as x86-64 finds it: the end of the highest of the x10
// arguments at x11 and the variables at x12, and room for the program's
// path above that. Changes only x13 to x17.
function __rt_find_top
    mov x13,xzr
    mov x14,x11
    mov x15,x10
1:  cbz x15,2f
    ldr x16,[x14],#8
    cmp x16,x13
    csel x13,x16,x13,hi
    sub x15,x15,#1
    b 1b
2:  mov x14,x12
3:  ldr x16,[x14],#8
    cbz x16,4f
    cmp x16,x13
    csel x13,x16,x13,hi
    b 3b
4:  cbz x13,6f
5:  ldrb w16,[x13],#1
    cbnz w16,5b
    // At least what lies between the program's path and the top.
    add x13,x13,#0x2,lsl #12
    add x13,x13,#0x400
6:  adrp x17,__rt_stack_top
    str x13,[x17,:lo12:__rt_stack_top]
    ret
end __rt_find_top

// Copies the x10 arguments at x11 and the variables at x12, which may be
// null, into a new mapping, laid out as Linux does with an empty auxiliary
// vector, and leaves the copies' lists in x11 and x12. That is since libc may
// have replaced or removed some variables, and C may write to them.
function __rt_copy_inputs
    stp x29,x30,[sp,#-48]!
    .cfi_def_cfa_offset 48
    .cfi_offset 29,-48
    .cfi_offset 30,-40
    mov x29,sp
    cbnz x12,1f
    // The null that ends the arguments serves as an empty list.
    add x12,x11,x10,lsl #3
1:  stp x11,x12,[sp,#16]
    str x10,[sp,#40]
    mov x13,xzr
    // Two nulls, and the auxiliary vector's end.
    mov x17,#32
    mov x14,x11
    bl __rt_list_size
    ldr x14,[sp,#24]
    bl __rt_list_size
    str x17,[sp,#32]
    add x9,x13,x17
    bl __rt_map
    cbnz x9,2f
    brk #0
2:  ldr x13,[sp,#32]
    add x13,x9,x13
    mov x11,x9
    ldr x14,[sp,#16]
    bl __rt_list_copy
    mov x12,x9
    ldr x14,[sp,#24]
    bl __rt_list_copy
    ldr x10,[sp,#40]
    ldp x29,x30,[sp],#48
    .cfi_restore 29
    .cfi_restore 30
    .cfi_def_cfa_offset 0
    ret
end __rt_copy_inputs

// Adds to x13 the size of the strings of the list at x14, and to x17 that
// of its entries. Changes x14 to x16.
function __rt_list_size
1:  ldr x15,[x14],#8
    cbz x15,3f
    add x17,x17,#8
2:  ldrb w16,[x15],#1
    add x13,x13,#1
    cbnz w16,2b
    b 1b
3:  ret
end __rt_list_size

// Copies the list at x14 to x9 and its strings to x13, and leaves x9 past
// the copy's null. Changes x14 to x16.
function __rt_list_copy
1:  ldr x15,[x14],#8
    cbz x15,3f
    str x13,[x9],#8
2:  ldrb w16,[x15],#1
    strb w16,[x13],#1
    cbnz w16,2b
    b 1b
3:  add x9,x9,#8
    ret
end __rt_list_copy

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

// Without C's startup, the main thread's block is mapped here. The
// runtime's words take the 64 bytes below the thread pointer, so the
// thread locals start at the first address aligned for them, and at least
// a page, that leaves room for those words and the thread pointer's 16.
// Alignment above a page needs the mapping to be that much longer.
function __rt_main_tls
    stp x29,x30,[sp,#-32]!
    .cfi_def_cfa_offset 32
    .cfi_offset 29,-32
    .cfi_offset 30,-24
    mov x29,sp
    bl __rt_tls_size
    mov x13,#4096
    cmp x11,x13
    csel x13,x11,x13,hi
    stp x12,x13,[sp,#16]
    sub x16,x13,#1
    add x14,x12,#0x40
    add x14,x14,x16
    bic x14,x14,x16
    sub x9,x10,x12
    add x9,x9,#0xfff
    and x9,x9,#-4096
    add x9,x9,x14
    add x9,x9,x13
    sub x9,x9,#4096
    bl __rt_map
    cbz x9,1f
    ldp x12,x13,[sp,#16]
    sub x16,x13,#1
    add x9,x9,x12
    add x9,x9,#0x40
    add x9,x9,x16
    bic x9,x9,x16
    sub x9,x9,x12
    bl __rt_tls_fill
    msr tpidr_el0,x9
    ldp x29,x30,[sp],#32
    .cfi_restore 29
    .cfi_restore 30
    .cfi_def_cfa_offset 0
    ret
1:  brk #0
end __rt_main_tls

// Gives in x10 RLIMIT_STACK, or the linked stack size if it is above 4 GiB or
// unknown, as Linux gave it when the program started, as x86-64 keeps it.
function __rt_stack_default
    adrp x10,__rt_default_stack
    ldr x10,[x10,:lo12:__rt_default_stack]
    cbz x10,3f
    ret
3:  sub sp,sp,#16
    .cfi_adjust_cfa_offset 16
    mov x0,xzr
    mov x1,#3
    mov x2,xzr
    mov x3,sp
    mov x8,#261
    svc #0
    ldr x10,[sp]
    add sp,sp,#16
    .cfi_adjust_cfa_offset -16
    cbnz x0,1f
    mov x0,#0x100000000
    cmp x10,x0
    b.ls 2f
1:  ldr x10,=__rt_stack_bytes
2:  adrp x0,__rt_default_stack
    str x10,[x0,:lo12:__rt_default_stack]
    ret
end __rt_stack_default

// Rewrites the AArch64 `struct stat` at x9 as x86-64's, which the standard
// library reads, in the 144 bytes there. Changes only x9 to x15.
function __rt_stat_x86
    ldp w10,w11,[x9,#16]
    ldp w12,w13,[x9,#24]
    ldr x14,[x9,#32]
    ldrsw x15,[x9,#56]
    str x11,[x9,#16]
    stp w10,w12,[x9,#24]
    stp w13,wzr,[x9,#32]
    str x14,[x9,#40]
    str x15,[x9,#56]
    stp xzr,xzr,[x9,#120]
    str xzr,[x9,#136]
    ret
end __rt_stat_x86

// poll(x0 fds, x1 count, w2 milliseconds or negative for no limit), as ppoll.
function __rt_poll
    sub sp,sp,#16
    .cfi_adjust_cfa_offset 16
    sxtw x9,w2
    mov x2,xzr
    tbnz x9,#63,1f
    mov x10,#1000
    udiv x11,x9,x10
    msub x12,x11,x10,x9
    mov x13,#0x4240
    movk x13,#0xf,lsl #16
    mul x12,x12,x13
    stp x11,x12,[sp]
    mov x2,sp
1:  mov x3,xzr
    mov x4,xzr
    mov x8,#73
    svc #0
    add sp,sp,#16
    .cfi_adjust_cfa_offset -16
    ret
end __rt_poll

// select, as pselect6 with no signal mask: x4 is a struct timeval, which it
// turns into a struct timespec and back, as select leaves the time not slept.
function __rt_select
    sub sp,sp,#32
    .cfi_adjust_cfa_offset 32
    str x4,[sp,#16]
    cbz x4,1f
    ldp x9,x10,[x4]
    mov x11,#1000
    mul x10,x10,x11
    stp x9,x10,[sp]
    mov x4,sp
1:  mov x5,xzr
    mov x8,#72
    svc #0
    ldr x4,[sp,#16]
    cbz x4,2f
    ldp x9,x10,[sp]
    mov x11,#1000
    udiv x10,x10,x11
    stp x9,x10,[x4]
2:  add sp,sp,#32
    .cfi_adjust_cfa_offset -32
    ret
end __rt_select

// Writing to a closed pipe then gives an error, where it would have killed the
// process, as on x86-64.
function __rt_ignore_pipes
    adrp x1,.Lignore_action
    add x1,x1,:lo12:.Lignore_action
    mov x0,#13
    mov x2,xzr
    mov x3,#8
    mov x8,#134
    svc #0
    ret
end __rt_ignore_pipes

.pushsection .rodata
.balign 8
// A struct sigaction whose handler is SIG_IGN.
.Lignore_action:
    .quad 1
    .zero 24
.popsection

// Gives this thread a stack from limit x12 to top x13.
function __rt_set_stack
    words x11
    stp x12,x13,[x11,#32]
    stp x12,x12,[x11]
    mov x28,x12
    mov x12,#1
    stp x13,x12,[x11,#16]
    ret
end __rt_set_stack

// Checks the limit if the caller is on its thread's own stack, and not
// otherwise. As in __rt_from_c, the reserve and guard below the limit are
// part of that stack: a caller just below the limit is still on it, and has
// overflowed. Changes only x9 to x11.
function __rt_stack_enter
    words x9
    ldr x10,[x9,#8]
    ldr x11,=__rt_reserve_bytes
    sub x10,x10,x11
    sub x10,x10,#0x10000
    cmp sp,x10
    b.lo 1f
    ldr x11,[x9,#16]
    cmp sp,x11
    b.hi 1f
    ldr x10,[x9,#8]
    str x10,[x9]
    mov x28,x10
    ret
1:  str xzr,[x9]
    mov x28,xzr
    ret
end __rt_stack_enter

// The main thread's stack may grow to RLIMIT_STACK below where it started,
// but no further than the machine's memory and swap, as on x86-64. The last
// __rt_reserve_bytes are left for the runtime and C.
function __rt_main_limit
    stp x29,x30,[sp,#-128]!
    .cfi_def_cfa_offset 128
    .cfi_offset 29,-128
    .cfi_offset 30,-120
    mov x29,sp
    mov x0,xzr
    mov x1,#3
    mov x2,xzr
    add x3,sp,#16
    mov x8,#261
    svc #0
    ldr x10,[sp,#16]
    ldr x12,=__rt_stack_bytes
    cmp x0,#0
    csel x10,x10,x12,eq
    // sysinfo counts in bytes on 64-bit Linux.
    add x0,sp,#16
    mov x8,#179
    svc #0
    ldp x11,x13,[sp,#48]
    ldr x14,[sp,#80]
    add x11,x11,x14
    cmp x0,#0
    csel x11,x11,x12,eq
    cmp x11,x12
    csel x11,x11,x12,hs
    // The most room that Linux is sure to leave, as on x86-64.
    ldr x13,=0x1551154542aa
    cmp x11,x13
    csel x11,x11,x13,ls
    cmp x10,x11
    csel x10,x10,x11,ls
    // Claims the stack as x86-64 does: rt_sigprocmask reads its set from
    // the lowest page, so Linux grows the stack to it or refuses with
    // EFAULT, before it refuses the operation with EINVAL. On a refusal it
    // tries half the size, and at most the default.
    adrp x13,__rt_stack_top
    ldr x13,[x13,:lo12:__rt_stack_top]
    add x14,sp,#128
    cmp x13,x14
    csel x13,x13,x14,hs
1:  and x14,x10,#-4096
    sub x14,x13,x14
    add x15,x14,#4096
    ldr x12,=__rt_reserve_bytes
    add x12,x15,x12
    add x16,x12,#16
    mov x17,sp
    cmp x16,x17
    b.hi 3f
    mov x0,#3
    mov x1,x14
    mov x2,xzr
    mov x3,#8
    mov x8,#135
    svc #0
    cmn x0,#22
    b.eq 2f
    ldr x12,=__rt_stack_bytes
    lsr x10,x10,#1
    cmp x10,x12
    csel x10,x10,x12,ls
    b 1b
    // No room for even a call is an overflow.
3:  brk #0
2:  bl __rt_set_stack
    ldp x29,x30,[sp],#128
    .cfi_restore 29
    .cfi_restore 30
    .cfi_def_cfa_offset 0
    ret
    .ltorg
end __rt_main_limit

// Starts a thread that calls the function at x9 with the argument x10, on a
// stack of x11 bytes, or as many as __rt_stack_default gives for 0. Gives in x9 whether Linux started it.
// The thread's region holds a guard, the stack and its thread locals. When
// the function returns, the thread unmaps its region using only registers,
// and exits.
function __rt_spawn
    stp x29,x30,[sp,#-48]!
    .cfi_def_cfa_offset 48
    .cfi_offset 29,-48
    .cfi_offset 30,-40
    mov x29,sp
    stp x9,x10,[sp,#16]
    cbnz x11,1f
    bl __rt_stack_default
    mov x11,x10
    // A stack over 2^47 bytes, which no address space holds, asks for
    // 2^47, as on x86-64, and Linux refuses it.
1:  mov x12,#1<<47
    cmp x11,x12
    csel x11,x12,x11,hi
    // Whole pages, as on x86-64, where the region's rounding is stack too.
    add x11,x11,#0xfff
    and x11,x11,#-4096
    // With C, libc has to know the thread, as its malloc keeps state there.
    ldr x12,=pthread_create
    cbnz x12,.Lspawn_c
    // A guard of 64 KiB is whole pages for any page size. The stack's limit
    // leaves __rt_reserve_bytes above it for the runtime and C.
    ldr x12,=__rt_reserve_bytes
    add x11,x11,x12
    add x11,x11,#0x10000
    str x11,[sp,#32]
    // Whole pages of thread locals end the region.
    bl __rt_tls_size
    ldr x13,[sp,#32]
    sub x14,x10,x12
    add x14,x14,#0xfff
    and x14,x14,#-4096
    add x14,x14,x13
    str x14,[sp,#40]
    mov x9,x14
    bl __rt_map
    cbz x9,.Lspawn_failed
    mov x15,x9
    // The guard is inaccessible only if the program was linked with guard pages.
    ldr x0,=__rt_guard_pages
    cbz x0,.Lspawn_unguarded
    mov x0,x15
    mov x1,#0x10000
    mov x2,xzr
    mov x8,#226
    svc #0
.Lspawn_unguarded:
    ldr x13,[sp,#32]
    add x9,x15,x13
    sub x9,x9,x12
    bl __rt_tls_fill
    ldp x16,x17,[sp,#16]
    ldr x14,[sp,#40]
    // CLONE_VM, FS, FILES, SIGHAND, THREAD and SYSVSEM, as on x86-64. The
    // thread sets its own TPIDR_EL0, which needs no help from Linux.
    // The stack starts below the runtime's words.
    mov x0,#0x0f00
    movk x0,#0x5,lsl #16
    sub x1,x9,#64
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
    bl __rt_make_room
.Lspawn_failed:
    mov x9,xzr
    ldp x29,x30,[sp],#48
    .cfi_restore 29
    .cfi_restore 30
    .cfi_def_cfa_offset 0
    ret
.Lspawn_c:
    str x11,[sp,#32]
    mov x0,#24
    bl malloc
    cbz x0,.Lspawn_failed
    ldp x16,x17,[sp,#16]
    ldr x11,[sp,#32]
    stp x16,x17,[x0]
    str x11,[x0,#16]
    str x0,[sp,#40]
    // A pthread_attr_t, then a pthread_t and the result.
    sub sp,sp,#80
    .cfi_adjust_cfa_offset 80
    mov x0,sp
    bl pthread_attr_init
    mov x0,sp
    mov x1,#1
    bl pthread_attr_setdetachstate
    mov x0,sp
    mov x1,#0x10000
    bl pthread_attr_setguardsize
    // libc keeps the thread's locals at the top of its stack. The stack's
    // limit leaves __rt_reserve_bytes, and what rounding adds, above
    // libc's guard for the runtime and C.
    bl __rt_tls_size
    ldr x1,[x29,#32]
    add x1,x1,x10
    ldr x2,=__rt_reserve_bytes
    add x1,x1,x2
    // 16 KiB more for libc's own records, rounded up to 64 KiB, so that C
    // has about as much room as on x86-64 before it reaches libc's guard.
    add x1,x1,#0x13,lsl #12
    add x1,x1,#0xfff
    and x1,x1,#-0x10000
    mov x0,sp
    bl pthread_attr_setstacksize
    add x0,sp,#64
    mov x1,sp
    adrp x2,__rt_pthread_entry
    add x2,x2,:lo12:__rt_pthread_entry
    ldr x3,[x29,#40]
    bl pthread_create
    str x0,[sp,#72]
    mov x0,sp
    bl pthread_attr_destroy
    ldr x9,[sp,#72]
    add sp,sp,#80
    .cfi_adjust_cfa_offset -80
    cbnz x9,1f
    mov x9,#1
    ldp x29,x30,[sp],#48
    .cfi_remember_state
    .cfi_restore 29
    .cfi_restore 30
    .cfi_def_cfa_offset 0
    ret
    .cfi_restore_state
1:  ldr x0,[sp,#40]
    bl free
    b .Lspawn_failed
.Lspawned:
    msr tpidr_el0,x3
    ldr x12,=__rt_reserve_bytes
    add x12,x12,x15
    add x12,x12,#0x10000
    mov x13,sp
    bl __rt_set_stack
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
    .ltorg
end __rt_spawn

    .weak pthread_create
    .weak pthread_key_create
    .weak pthread_setspecific
    .weak __rt_destroy_locals

// C calls Rattle's function x16 here, with x17 bytes of arguments on its
// stack. The call stays on the stack that it came on if the thread's record
// names that stack. Its reserve and guard count as part of it, so that
// endless recursion overflows instead of borrowing stack after stack.
// Otherwise nothing says where C's stack ends, so the call borrows a region
// of the default stack's size, which it unmaps as it returns. The record then
// names the thread's own stack again: if C switches between coroutines, calls
// may return in any order.
function __rt_from_c
    words x9
    ldp x10,x11,[x9,#8]
    ldr x12,=__rt_reserve_bytes
    sub x10,x10,x12
    sub x10,x10,#0x10000
    cmp sp,x10
    b.lo 1f
    cmp sp,x11
    b.hi 1f
    br x16
1:  stp x29,x30,[sp,#-192]!
    .cfi_def_cfa_offset 192
    .cfi_offset 29,-192
    .cfi_offset 30,-184
    mov x29,sp
    .cfi_def_cfa 29,192
    stp x0,x1,[sp,#16]
    stp x2,x3,[sp,#32]
    stp x4,x5,[sp,#48]
    stp x6,x7,[sp,#64]
    stp x8,x16,[sp,#80]
    str x17,[sp,#96]
    stp d0,d1,[sp,#112]
    stp d2,d3,[sp,#128]
    stp d4,d5,[sp,#144]
    stp d6,d7,[sp,#160]
    str x19,[sp,#176]
    .cfi_offset 19,-16
    // A call before the start code has run, as from a C constructor, panics.
    adrp x10,__rt_stack_top
    ldr x10,[x10,:lo12:__rt_stack_top]
    cbnz x10,6f
    udf #0
6:  ldr x10,[x9,#24]
    cbnz x10,2f
    bl __rt_adopt
2:  bl __rt_stack_default
    // A guard of 64 KiB, and the reserve below the limit.
    ldr x9,=__rt_reserve_bytes
    add x9,x9,x10
    add x9,x9,#0x10000
    str x9,[x29,#104]
    bl __rt_map
    cbnz x9,3f
    brk #0
3:  str x9,[x29,#184]
    ldr x0,=__rt_guard_pages
    cbz x0,.Lfrom_c_unguarded
    mov x0,x9
    mov x1,#0x10000
    mov x2,xzr
    mov x8,#226
    svc #0
.Lfrom_c_unguarded:
    ldr x9,[x29,#184]
    ldr x10,[x29,#104]
    add x13,x9,x10
    ldr x12,=__rt_reserve_bytes
    add x12,x12,x9
    add x12,x12,#0x10000
    words x14
    stp x12,x12,[x14]
    str x13,[x14,#16]
    // C's stack arguments go to the top of the borrowed region.
    ldr x17,[x29,#96]
    add x17,x17,#15
    and x17,x17,#-16
    sub x15,x13,x17
    add x12,x29,#192
    mov x11,xzr
4:  cmp x11,x17
    b.hs 5f
    ldr x10,[x12,x11]
    str x10,[x15,x11]
    add x11,x11,#8
    b 4b
5:  words x10
    ldr x11,[x10,#48]
    add x11,x11,#1
    str x11,[x10,#48]
    ldp x0,x1,[x29,#16]
    ldp x2,x3,[x29,#32]
    ldp x4,x5,[x29,#48]
    ldp x6,x7,[x29,#64]
    ldp x8,x16,[x29,#80]
    ldp d0,d1,[x29,#112]
    ldp d2,d3,[x29,#128]
    ldp d4,d5,[x29,#144]
    ldp d6,d7,[x29,#160]
    mov x19,x29
    mov sp,x15
    blr x16
    mov sp,x19
    mov x29,x19
    stp x0,x1,[x29,#16]
    stp d0,d1,[x29,#112]
    stp d2,d3,[x29,#128]
    words x10
    ldr x11,[x10,#48]
    sub x11,x11,#1
    str x11,[x10,#48]
    words x9
    ldp x10,x11,[x9,#32]
    stp x10,x10,[x9]
    str x11,[x9,#16]
    ldr x0,[x29,#184]
    ldr x1,[x29,#104]
    mov x8,#215
    svc #0
    ldp x0,x1,[x29,#16]
    ldp d0,d1,[x29,#112]
    ldp d2,d3,[x29,#128]
    ldr x19,[x29,#176]
    ldp x29,x30,[sp],#192
    .cfi_def_cfa 31,0
    .cfi_restore 19
    .cfi_restore 29
    .cfi_restore 30
    ret
end __rt_from_c

// Marks the thread of the record at x9 as one that foreign code started,
// whose locals are dropped as it ends.
function __rt_adopt
    mov x10,#1
    str x10,[x9,#24]
    adrp x10,__rt_key
    ldr x0,[x10,:lo12:__rt_key]
    cbz x0,1f
    sub x0,x0,#1
    mov x1,#1
    b pthread_setspecific
1:  ret
end __rt_adopt

// libc calls this as a thread that foreign code started ends. A later call,
// as from one of C's destructors, gets new thread locals and marks the thread
// again, so libc calls this again.
function __rt_end_thread
    stp x29,x30,[sp,#-16]!
    .cfi_def_cfa_offset 16
    .cfi_offset 29,-16
    .cfi_offset 30,-8
    mov x29,sp
    // A call is still out: ask libc to call this again, in its next round.
    words x9
    ldr x10,[x9,#48]
    cbz x10,0f
    adrp x10,__rt_key
    ldr x0,[x10,:lo12:__rt_key]
    sub x0,x0,#1
    mov x1,#1
    bl pthread_setspecific
    ldp x29,x30,[sp],#16
    .cfi_remember_state
    .cfi_restore 29
    .cfi_restore 30
    .cfi_def_cfa_offset 0
    ret
    .cfi_restore_state
0:  ldr x16,=__rt_destroy_locals
    cbz x16,1f
    blr x16
1:  mrs x9,tpidr_el0
    add x10,x9,#:tprel_hi12:__rt_locals_start,lsl #12
    add x10,x10,#:tprel_lo12_nc:__rt_locals_start
    add x11,x9,#:tprel_hi12:__rt_locals_end,lsl #12
    add x11,x11,#:tprel_lo12_nc:__rt_locals_end
2:  cmp x10,x11
    b.hs 3f
    strb wzr,[x10],#1
    b 2b
3:  words x9
    str xzr,[x9,#24]
    ldp x29,x30,[sp],#16
    .cfi_restore 29
    .cfi_restore 30
    .cfi_def_cfa_offset 0
    ret
    .ltorg
end __rt_end_thread

    .weak pthread_attr_init
    .weak pthread_attr_setdetachstate
    .weak pthread_attr_setguardsize
    .weak pthread_attr_setstacksize
    .weak pthread_attr_destroy
    .weak malloc
    .weak free

// Where a thread that libc started for __rt_spawn begins, with the entry,
// argument and stack size at x0, which it frees.
function __rt_pthread_entry
    stp x29,x30,[sp,#-48]!
    .cfi_def_cfa_offset 48
    .cfi_offset 29,-48
    .cfi_offset 30,-40
    mov x29,sp
    str x28,[sp,#40]
    .cfi_offset 28,-8
    ldp x16,x17,[x0]
    ldr x12,[x0,#16]
    stp x16,x17,[sp,#16]
    str x12,[sp,#32]
    bl free
    add x13,sp,#48
    ldr x12,[sp,#32]
    sub x12,x13,x12
    bl __rt_set_stack
    ldp x16,x0,[sp,#16]
    blr x16
    mov x0,xzr
    ldr x28,[sp,#40]
    ldp x29,x30,[sp],#48
    .cfi_restore 28
    .cfi_restore 29
    .cfi_restore 30
    .cfi_def_cfa_offset 0
    ret
end __rt_pthread_entry

// Rattle's mapping primitives return null on an error. Linux rounds
// lengths to its own page size. No 4 KiB page arithmetic is needed.
// The routines below follow x86-64's in pages.rt, which the shared proofs
// describe. Linux refuses to map 0 bytes, so that maps 1.
function __rt_map
    mov x0,xzr
    cmp x9,#0
    csinc x1,x9,xzr,ne
    mov x2,#3
    mov x3,#0x22
    mov x4,#-1
    mov x5,xzr
    mov x8,#222
    svc #0
    cmp x0,#0
    b.lt 1f
    mov x9,x0
    ret
    // On a refusal it first unmaps any regions in the slots.
1:  stp x29,x30,[sp,#-16]!
    .cfi_def_cfa_offset 16
    .cfi_offset 29,-16
    .cfi_offset 30,-8
    mov x29,sp
    bl __rt_make_room
    mov x9,xzr
    ldp x29,x30,[sp],#16
    .cfi_restore 29
    .cfi_restore 30
    .cfi_def_cfa_offset 0
    ret
end __rt_map

// Empties the slots, slot 0 then 1, unmapping the default-sized region of a
// nonzero one, as make_room in slots.rt does.
function __rt_make_room
    stp x29,x30,[sp,#-32]!
    .cfi_def_cfa_offset 32
    .cfi_offset 29,-32
    .cfi_offset 30,-24
    mov x29,sp
    bl __rt_stack_default
    add x10,x10,#0xfff
    and x10,x10,#-4096
    ldr x12,=__rt_reserve_bytes
    add x10,x10,x12
    add x10,x10,#0x10000
    str x10,[sp,#16]
    bl __rt_tls_size
    ldr x13,[sp,#16]
    sub x10,x10,x12
    add x10,x10,#0xfff
    and x10,x10,#-4096
    add x13,x13,x10
    str x13,[sp,#16]
    adrp x14,__rt_slots
    add x14,x14,:lo12:__rt_slots
    swpal xzr,x0,[x14]
    cbz x0,2f
    ldr x1,[sp,#16]
    mov x8,#215
    svc #0
2:  add x14,x14,#8
    swpal xzr,x0,[x14]
    cbz x0,3f
    ldr x1,[sp,#16]
    mov x8,#215
    svc #0
3:  ldp x29,x30,[sp],#32
    .cfi_restore 29
    .cfi_restore 30
    .cfi_def_cfa_offset 0
    ret
    .ltorg
end __rt_make_room

// Gives null without asking Linux unless 0 < x10 <= x11 <= USABLE_BYTES and
// x9 <= min(USABLE_BYTES - x11, sp).
function __rt_remap
    cbz x10,1f
    cmp x10,x11
    b.hi 1f
    // USABLE_BYTES, 2^47 less two pages.
    movz x12,#0xe000
    movk x12,#0xffff,lsl #16
    movk x12,#0x7fff,lsl #32
    cmp x11,x12
    b.hi 1f
    sub x12,x12,x11
    mov x13,sp
    cmp x12,x13
    csel x12,x12,x13,lo
    cmp x9,x12
    b.hi 1f
    mov x0,x9
    mov x1,x10
    mov x2,x11
    mov x3,#1
    mov x8,#216
    svc #0
    cmp x0,#0
    csel x9,x0,xzr,ge
    ret
1:  mov x9,xzr
    ret
end __rt_remap

// Unmapping 0 bytes asks Linux nothing. Gives Linux's answer in x0.
function __rt_unmap
    cbz x10,1f
    mov x0,x9
    mov x1,x10
    mov x8,#215
    svc #0
1:  ret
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

// Waits while the u32 at x9 is w10: for good if x12 is zero, and otherwise
// for x11 nanoseconds, where none only yields, as x86-64's routine does.
function __rt_wait
    mov x3,xzr
    cbz x12,1f
    cbnz x11,2f
    mov x8,#124
    svc #0
    ret
2:  movz x12,#0xca00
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
1:  mov x0,x9
    mov x1,#128
    mov w2,w10
    mov x8,#98
    svc #0
    ret
end __rt_wait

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
