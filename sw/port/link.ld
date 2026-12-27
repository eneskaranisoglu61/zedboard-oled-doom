/* WAD 0x10000000 adresine ayrica yuklenir */
ENTRY(_start)
MEMORY { DDR (rwx) : ORIGIN = 0x00200000, LENGTH = 0x0FC00000 }
SECTIONS {
  .text : { KEEP(*(.text.start)) *(.text*) *(.rodata*) KEEP(*(.init_array*)) } > DDR
  .preinit_array : { __preinit_array_start = .; KEEP(*(.preinit_array*)) __preinit_array_end = .; } > DDR
  .init_a : { __init_array_start = .; __init_array_end = .; __fini_array_start = .; __fini_array_end = .; } > DDR
  .ARM.extab : { *(.ARM.extab*) } > DDR
  .ARM.exidx : { __exidx_start = .; *(.ARM.exidx*) __exidx_end = .; . = ALIGN(8); } > DDR
  .data ALIGN(8) : { __data_start = .; *(.data*) . = ALIGN(8); __data_end = .; } > DDR
  .bss (NOLOAD) : { . = ALIGN(8); __bss_start = .; *(.bss*) *(COMMON) . = ALIGN(8); __bss_end = .; } > DDR
  .noinit (NOLOAD) : { . = ALIGN(16384); *(.noinit*) . = ALIGN(8); __data_backup = .; . += SIZEOF(.data); . = ALIGN(8);
     . += 0x1000; __exc_stack_top = .; . += 0x100000; __stack_top = .; __heap_start = .; } > DDR
  __heap_end = 0x0FE00000;
}
