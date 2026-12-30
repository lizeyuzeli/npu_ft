ENTRY(_start)
SECTIONS {
  . = 0;
  .text : { *(.text.start) *(.text*) }
  . = 0x10000;
  .data : { BYTE(0); *(.rodata*) *(.data*) *(.sdata*) *(.bss*) *(.sbss*) *(COMMON) }
  ASSERT(. < 0x17800, "DTCM stack overlap")
}
