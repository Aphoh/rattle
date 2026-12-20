/* The statics too large for ADRP's 4 GiB go after the rest of the data, as
   x86-64's medium model puts them. Then the location counter goes back, so
   that _end, which libc reaches with ADRP too, stays before them. They start
   on a new page, as libc may use the rest of the page that holds _end.
   Before them, __rt_main_block is the main thread's thread-local block when
   C's startup doesn't make one: a page for the runtime's words and the
   thread pointer, the PT_TLS segment's pages, and room to align it. */
SECTIONS
{
  .rt_main_tls (NOLOAD) : ALIGN(0x1000) {
    __rt_main_block = .;
    . += 0x2000 + ALIGN(SIZEOF(.tdata) + SIZEOF(.tbss) + 2 * MAX(ALIGNOF(.tdata), ALIGNOF(.tbss)), 0x1000)
      + 2 * MAX(ALIGNOF(.tdata), ALIGNOF(.tbss));
    __rt_main_block_end = .;
  }
  __rt_large_from = .;
  .lrodata ALIGN(0x10000) : { *(.lrodata .lrodata.*) }
  .ldata : { *(.ldata .ldata.*) }
  .lbss : { *(.lbss .lbss.*) }
  . = __rt_large_from;
}
INSERT AFTER .bss;
