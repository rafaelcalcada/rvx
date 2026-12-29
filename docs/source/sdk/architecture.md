# RVX SDK Architecture

The [RVX SDK](https://github.com/rafaelcalcada/rvx-sdk) supplies the startup code, peripheral drivers and build settings for an application that runs in RVX RAM. The [RVX SDK Reference](reference/index.md) lists the public C functions by module.

## SDK Files

| Path in `sdk/` | Purpose |
| --- | --- |
| `include/rvx.h` | Includes the public headers and defines peripheral addresses such as `RVX_UART0`. |
| `include/rvx_*.h` | Defines register layouts, inline drivers, control and status register (CSR) macros and trap causes. |
| `source/rvx_startup.S` | Sets up the execution environment and calls `main`. |
| `source/rvx_trap.c` | Provides the default machine trap entry and weak interrupt and exception handlers. |
| `source/rvx_i2c.c` | Implements I2C transactions. |
| `RVXToolchain.cmake`, `RVXConfig.cmake` | Select the cross-compiler and provide the `rvx_sdk` target and boot image generator. |
| `rvx.ld` | Places the boot header, code and data in RAM and defines the stack and heap boundaries. |

## Startup and Initialization

The [bootloader](../hardware-reference.md#boot-process) transfers control to the address in the image header. The SDK entry point, `__rvx_startup`, loads the global and stack pointers, clears `.bss` and calls `__libc_init_array` before entering `main`. Initialized data is already in RAM. If `main` returns, startup calls `__libc_fini_array` and loops indefinitely. The SDK provides weak, empty defaults for both library hooks.

Call [rvx_init()](reference/rvx_init.md) in machine mode to record the system clock frequency and install a trap handler. Use the actual clock frequency in Hz. Changing this value affects divisor calculations for UART, SPI and I2C without changing the hardware clock.

The [Hello World example](https://github.com/rafaelcalcada/rvx/tree/main/examples/hello_world) uses a 12 MHz clock.

```c
#include "rvx.h"

void main(void)
{
  const RvxSetup setup = {
      .clock_frequency = 12000000U,
      .trap_handler = RVX_DEFAULT_TRAP_HANDLER
  };
  rvx_init(&setup);
  rvx_uart_set_baud_rate(RVX_UART0, 9600U);
  rvx_uart_print(RVX_UART0, "Hello World, RVX!\n");
}
```

## Peripheral Drivers

Pass the controller address as the first argument to a driver. The inline functions access memory-mapped registers through volatile fields. For example, preload the output latch before enabling GPIO pin 0 to drive it high immediately.

```c
rvx_gpio_pin_set(RVX_GPIO0, 0);
rvx_gpio_pin_direction(RVX_GPIO0, 0, RVX_GPIO_OUTPUT);
```

The [GPIO example](https://github.com/rafaelcalcada/rvx/tree/main/examples/gpio) also reads a button on pin 1, so it needs at least two pins. Check the [hardware configuration](../hardware-reference.md#configuration-parameters) and board connections. The [SPI example](https://github.com/rafaelcalcada/rvx/tree/main/examples/spi) controls chip select explicitly. The [I2C example](https://github.com/rafaelcalcada/rvx/tree/main/examples/i2c) reads a sensor register with a repeated START. I2C requires [pull-ups on both lines](../integration-guide.md#connect-i2c-devices).

### Interrupts

Install the trap entry before [enabling interrupts](reference/rvx_interrupt_enable_m.md). The [default trap handler](reference/rvx_trap_handler.md) passes `mcause` to `rvx_interrupt_handler` or `rvx_exception_handler`. Supply a strong definition of the appropriate handler in the application. The weak defaults attempt to report an error over UART0 and halt.

- The [UART example](https://github.com/rafaelcalcada/rvx/tree/main/examples/uart) enables PLIC source 1 and assigns it a priority above the threshold. On an external interrupt, the handler claims the source, reads the received byte and completes the claim.
- The [timer example](https://github.com/rafaelcalcada/rvx/tree/main/examples/timer) sets a compare value in clock cycles and resets the count in the handler. Timer and software interrupts reach the core directly. See [Interrupts and Exceptions](../hardware-reference.md#interrupts-and-exceptions).

## Compilation and Linking

Configure CMake with `--toolchain sdk/RVXToolchain.cmake` and enable the C and ASM languages. Set `RVX_DIR` to the SDK directory and select the RAM size and instruction set before loading the package. The [Developer Guide](../developer-guide.md#build-the-application) gives a complete build configuration.

```cmake
find_package(RVX CONFIG REQUIRED)
add_executable(app main.c)
target_link_libraries(app PRIVATE rvx_sdk)
rvx_generate_boot_image(app)
```

The `rvx_sdk` interface target adds the SDK sources, includes, compiler options and linker script to the application. The default architecture is `rv32i_zicsr` with the `ilp32` ABI. RV32E uses `ilp32e`. Only enable instruction extensions implemented by the processor.

### Memory Layout

The linker script reserves the first 4 KiB of the [address space](../hardware-reference.md#memory-map) for boot. Set `RVX_RAM_SIZE_IN_BYTES` to match the hardware. The SDK defaults to 8192 bytes.

| RAM region | Contents |
| --- | --- |
| `0x00001000` through `0x0000100F` | Four 32-bit words containing the RVX magic number, entry point, image size in bytes and RV32 marker. |
| `.text` and `.data` | Startup, application code, read-only data and initialized variables. The boot image ends after `.data`. |
| `.bss` | Uninitialized static storage, cleared by startup and omitted from the image. |
| Remaining RAM | `__heap_start` follows `.bss` on an eight-byte boundary. The stack grows down from `__stack_top` at the end of RAM. |

The linker requires at least `RVX_MIN_FREE_SPACE_IN_BYTES` between the heap start and stack top, 2048 bytes by default. This check cannot predict runtime stack use.

## Boot Images

After linking, `rvx_generate_boot_image(app)` uses the toolchain to create `app.bin` for [SPI flash](../integration-guide.md#boot-from-spi-flash) and `app.mem` for RAM initialization through `BOOT_IMAGE_PATH`. It also saves `app.elf` and `app.disasm` for debugging. A bootable SPI flash image takes precedence over preloaded RAM.
