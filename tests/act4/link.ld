/* SPDX-License-Identifier: MIT */
/* Match the RVX simulator's 2 MiB RAM at 0x00001000. */
RAM_ORIGIN = 0x00001000;
RAM_LENGTH = 0x00200000;
TEST_BASE = RAM_ORIGIN;
TOHOST_ADDRESS = 0x00200ff0;
NUM_HARTS = 1;
STACK_SIZE = 0x00020000;

OUTPUT_ARCH("riscv")
ENTRY(rvtest_entry_point)

MEMORY
{
  ram (rwx) : ORIGIN = RAM_ORIGIN, LENGTH = RAM_LENGTH
}

PROVIDE(__stack_size = STACK_SIZE);
PROVIDE(__num_harts = NUM_HARTS);

SECTIONS
{
  ASSERT(TEST_BASE >= ORIGIN(ram) && TEST_BASE < ORIGIN(ram) + LENGTH(ram),
         "TEST_BASE is outside RVX RAM")

  .boot_header TEST_BASE : {
    LONG(0x52565830)
    LONG(rvtest_entry_point)
    LONG(__rvx_boot_image_size)
    LONG(0x52563332)
  } > ram

  .text.init   : { *(.text.init) } > ram
  .text.rvtest . : { *(.text.rvtest) *(.text.rvtest.*) } > ram

  . = ALIGN(0x4000);
  .rodata . : { *(.rodata) *(.rodata.*) *(.srodata) *(.srodata.*) } > ram
  .data   . : { *(.data) *(.data.*) *(.sdata) *(.sdata.*) } > ram

  . = ALIGN(16);
  .bss . : {
    __bss_start = .;
    *(.sbss) *(.sbss.*) *(.bss) *(.bss.*) *(COMMON)
    . = ALIGN(16);
    __bss_end = .;
  } > ram

  . = ALIGN(16);
  __stack_bottom = .;
  . += __stack_size * __num_harts;
  __stack_top = .;

  . = ALIGN(0x1000);
  .text.rvmodel . : { *(.text.rvmodel) *(.text.rvmodel.*) *(.text) *(.text.*) } > ram
  _end = ALIGN(0x1000);

  .tohost TOHOST_ADDRESS : { KEEP(*(.tohost)) } > ram

  PROVIDE(__rvx_boot_image_size = _end - TEST_BASE);

  ASSERT(_end <= ORIGIN(ram) + LENGTH(ram), "ACT ELF exceeds RVX RAM")
  ASSERT(TOHOST_ADDRESS >= _end && TOHOST_ADDRESS + SIZEOF(.tohost) <= ORIGIN(ram) + LENGTH(ram),
         "tohost is outside RVX RAM or overlaps the ACT ELF")
}
