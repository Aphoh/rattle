/* The statics too large for ADRP's 4 GiB go after the rest of the data, as
   x86-64's medium model puts them. Then the location counter goes back, so
   that _end, which libc reaches with ADRP too, stays before them. They start
   on a new page, as libc may use the rest of the page that holds _end. */
SECTIONS
{
  __rt_large_from = .;
  .lrodata ALIGN(0x10000) : { *(.lrodata .lrodata.*) }
  .ldata : { *(.ldata .ldata.*) }
  .lbss : { *(.lbss .lbss.*) }
  . = __rt_large_from;
}
INSERT AFTER .bss;
