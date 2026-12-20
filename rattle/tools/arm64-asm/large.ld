/* The statics too large for ADRP's 4 GiB go after the rest of the data, as
   x86-64's linker script places them, so the small ones stay in reach. */
SECTIONS
{
  .lrodata : { *(.lrodata .lrodata.*) }
  .ldata : { *(.ldata .ldata.*) }
  .lbss : { *(.lbss .lbss.*) }
}
INSERT AFTER .bss;
