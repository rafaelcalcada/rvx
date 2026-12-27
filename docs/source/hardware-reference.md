# RVX Hardware Reference

## Architecture Overview

RVX is a 32-bit RISC-V microcontroller that integrates a processor core, on-chip memory, and a set of peripherals in the top-level Verilog module [`rvx`](https://github.com/rafaelcalcada/rvx/blob/main/rtl/rvx.v).

The following diagram shows how these components are interconnected.

<figure class="rvx-architecture" markdown="block">
  [![RVX architecture showing both buses connected to RAM, the timer connected directly to the core, and the UART connected through the PLIC.](images/rvx_architecture.svg)](images/rvx_architecture.svg)
  <figcaption>RVX system architecture. The software interrupt register and its direct connection to the processor core are omitted for clarity.</figcaption>
</figure>

### Processor Core { #overview-processor-core }

The RVX processor implements the RV32I base instruction set by default, with 32 integer registers. Setting the `ENABLE_E` parameter to `1` at synthesis time selects RV32E instead, reducing the register count to 16. Both configurations include the Zicsr extension, which provides instructions for accessing control and status registers (CSRs).

Three optional extensions complement the base instruction set. The C extension reduces code size by providing 16-bit encodings for common instructions. The Zmmul extension adds hardware support for integer multiplication, while the M extension includes all Zmmul instructions and adds integer division and remainder operations.

The processor overlaps instruction execution across three pipeline stages.

| Stage | Function |
| --- | --- |
| 0 — Instruction fetch | Fetches the instruction at the current program counter. |
| 1 — Decode, branch, and jump | Decodes the instruction, reads its operands, and resolves branches and jumps. |
| 2 — Execute and writeback | Completes the operation and writes the result to the destination register, if applicable. |

By overlapping these stages, the processor can fetch a new instruction while decoding the previous one and completing an earlier operation. When an instruction depends on the result of its immediate predecessor, the register file forwards the result directly from stage 2 to stage 1. Operations that require additional clock cycles, such as integer division, stall the pipeline until the result is available.

The processor supports two privilege modes, machine mode (M-mode) and user mode (U-mode). It starts in M-mode after reset and handles all traps in M-mode, regardless of the privilege mode in which they occur.

### Interconnect

RVX follows a modified Harvard architecture. The processor fetches instructions and accesses data through separate 32-bit buses. Both buses connect to a shared dual-port RAM, allowing the processor to fetch an instruction and read or write data in the same clock cycle. The data bus also provides access to the peripheral registers.

Each bus connects to its own instance of [`rvx_interconnect`](https://github.com/rafaelcalcada/rvx/blob/main/rtl/interconnect/rvx_interconnect.v), which decodes the address of each request and routes it to the appropriate memory or peripheral according to the system [memory map](#memory-map).

| Bus | Access | Destinations |
| --- | --- | --- |
| Instruction bus (`rvx_ibus`) | Read-only | Bootloader ROM and RAM |
| Data bus (`rvx_dbus`) | Read/write | RAM and peripheral registers |

### Memory

RVX uses two types of on-chip memory. A small ROM holds the bootloader that runs after reset, while a larger RAM holds the application code and data during execution.

#### Bootloader ROM { #overview-bootloader-rom }

The processor begins execution at address `0x00000000`, where the bootloader ROM is mapped. The ROM occupies the first 512 bytes of the 4 KiB region reserved for boot, which extends from `0x00000000` through `0x00000FFF`.

The bootloader prepares the application for execution in RAM before transferring control to it.

#### Dual-Port RAM { #overview-dual-port-ram }

RAM begins at `0x00001000`, immediately after the region reserved for boot. Its capacity is configurable at synthesis time through the `RAM_SIZE_IN_BYTES` parameter, which determines the upper limit of the [RAM address range](#memory-map).

Application code, data, and the stack share this memory. A read-only port connects to the instruction bus, while a separate read/write port connects to the data bus. The two ports can operate simultaneously, allowing the processor to continue fetching instructions while accessing application data.

### Peripherals { #overview-peripherals }

In addition to RAM, the processor can access seven on-chip peripherals through the data bus. Each peripheral occupies a dedicated address range in the memory map, where its registers provide the interface between software and hardware.

The UART, SPI, and I2C controllers allow the processor to communicate with external devices over serial interfaces. GPIO gives software direct control over individual digital pins.

The remaining three peripherals provide the processor's interrupt infrastructure. These are the timer, the software interrupt register, and the Platform-Level Interrupt Controller (PLIC).

| Peripheral | Function |
| --- | --- |
| [UART](https://github.com/rafaelcalcada/rvx/blob/main/rtl/peripherals/rvx_uart.v) | Transmits and receives asynchronous serial data. |
| [SPI](https://github.com/rafaelcalcada/rvx/blob/main/rtl/peripherals/rvx_spi.v) | Exchanges data with SPI devices, including the external boot flash. |
| [I2C](https://github.com/rafaelcalcada/rvx/blob/main/rtl/peripherals/rvx_i2c.v) | Communicates with devices over shared clock and data lines. |
| [GPIO](https://github.com/rafaelcalcada/rvx/blob/main/rtl/peripherals/rvx_gpio.v) | Controls the direction and logic level of individual digital pins. |
| [Timer](https://github.com/rafaelcalcada/rvx/blob/main/rtl/peripherals/rvx_timer.v) | Counts clock cycles and generates an interrupt when the count reaches or exceeds the compare value. |
| [Software interrupt register](https://github.com/rafaelcalcada/rvx/blob/main/rtl/peripherals/rvx_software_irq.v) | Lets software assert or clear the machine software interrupt. |
| [Platform-Level Interrupt Controller (PLIC)](https://github.com/rafaelcalcada/rvx/blob/main/rtl/peripherals/rvx_plic.v) | Prioritizes external interrupt requests and signals the processor when a request exceeds the configured threshold. |

## Configuration Parameters

The parameters of the top-level module [`rvx`](https://github.com/rafaelcalcada/rvx/blob/main/rtl/rvx.v) allow you to customize the hardware at synthesis time. The table below describes the available parameters and their default values.

| Parameter | Default | Description |
| --- | --- | --- |
| `RAM_SIZE_IN_BYTES` | `8192` | Size of the internal RAM in bytes (8 KiB by default). |
| `BOOT_IMAGE_PATH` | `""` | Path to a `.mem` file used to initialize RAM during simulation or FPGA configuration. An empty string disables initialization from a file. |
| `GPIO_PIN_COUNT` | `1` | Number of general-purpose input/output (GPIO) pins, from 1 to 32. |
| `ENABLE_E` | `0` | Set to `1` to enable the RISC-V E base ISA, which provides 16 general-purpose registers instead of 32, and uses the `ilp32e` ABI. |
| `ENABLE_C` | `0` | Set to `1` to enable the RISC-V compressed instruction extension, which can reduce application code size. |
| `ENABLE_M` | `0` | Set to `1` to enable integer multiplication, division, and remainder instructions in hardware. |
| `ENABLE_ZMMUL` | `0` | Set to `1` to enable integer multiplication without a hardware divider. |

The default configuration implements an RV32I processor with the Zicsr extension, 8 KiB of RAM, and a single GPIO pin. All parameters are fixed at synthesis time and cannot be changed by software at run time.

Because the dual-port RAM is organized into 32-bit words, `RAM_SIZE_IN_BYTES` must be a positive multiple of four.

The `ENABLE_*` parameters accept either `0` or `1`. Since the M extension includes all instructions defined by Zmmul, setting both `ENABLE_M` and `ENABLE_ZMMUL` to `1` produces the same hardware as enabling M alone. The Zicsr extension is always enabled.

## Boot Process

After reset, the processor begins executing the bootloader from ROM in machine mode. The bootloader locates a valid application image and transfers control to the application in RAM.

The bootloader first checks the external SPI flash for a valid boot image. If it finds one, it copies the application into RAM. Otherwise, it checks whether RAM already contains a valid image. On an FPGA, for example, the bitstream can initialize RAM with the application, allowing the system to boot without an external flash device.

Once a valid application is available in RAM, the bootloader jumps to its entry point. From that point on, the processor fetches application instructions directly from RAM.

## Memory Map

RVX uses a 32-bit address space shared by on-chip memory and peripheral registers. The [interconnect](#interconnect) decodes each address independently on the instruction and data buses, determining which devices the processor can access through each bus.

The following table shows the RVX memory map and the access permissions for each bus.

| Region | Start address | Region size | Instruction bus | Data bus |
| --- | --- | --- | --- | --- |
| Bootloader ROM | `0x00000000` | 4 KiB | Read | — |
| Dual-port RAM | `0x00001000` | `RAM_SIZE_IN_BYTES` | Read | Read/write |
| PLIC | `0x0C000000` | 64 MiB | — | Read/write |
| UART | `0x40000000` | 16 bytes | — | Read/write |
| Timer | `0x40001000` | 32 bytes | — | Read/write |
| GPIO | `0x40002000` | 32 bytes | — | Read/write |
| SPI | `0x40003000` | 32 bytes | — | Read/write |
| I2C | `0x40004000` | 16 bytes | — | Read/write |
| Software interrupt register | `0x40006000` | 4 bytes | — | Read/write |

## Interrupts and Exceptions

The RVX processor core has three interrupt inputs corresponding to the machine-level interrupt types defined by the RISC-V architecture. Each input is connected to a dedicated memory-mapped device that controls the corresponding interrupt source.

| Interrupt | Core input | Connected device |
| --- | --- | --- |
| Machine external | `irq_external` | [Platform-Level Interrupt Controller (PLIC)](https://github.com/rafaelcalcada/rvx/blob/main/rtl/peripherals/rvx_plic.v) |
| Machine software | `irq_software` | [Software interrupt register](https://github.com/rafaelcalcada/rvx/blob/main/rtl/peripherals/rvx_software_irq.v) |
| Machine timer | `irq_timer` | [Timer](https://github.com/rafaelcalcada/rvx/blob/main/rtl/peripherals/rvx_timer.v) |

The PLIC manages up to 16 external interrupt sources, each with an individually configurable priority. A programmable priority threshold determines which enabled sources can trigger an external interrupt on the processor core.

In addition to asynchronous interrupts, the processor handles synchronous exceptions that arise during instruction execution. These include illegal instructions, misaligned memory accesses, access faults, breakpoints, and environment calls.

Both interrupts and exceptions transfer control to a machine-mode trap handler. On trap entry, the processor records the cause of the trap in `mcause` and the return address in `mepc`. The most significant bit of `mcause` distinguishes interrupts (`1`) from exceptions (`0`). For certain exceptions, the processor also writes additional information to `mtval`, such as the offending instruction or the address that caused the exception. For all other traps, it writes zero to `mtval`.

When multiple trap conditions occur simultaneously, the [processor core](https://github.com/rafaelcalcada/rvx/blob/main/rtl/core/rvx_core_csr_file.v) gives synchronous exceptions priority over interrupts. The following table lists all supported exceptions and interrupts in descending order of priority, from highest to lowest, along with their corresponding `mcause` values.

| Type | Cause | `mcause` |
| --- | --- | --- |
| Exception | Instruction access fault | `0x00000001` |
| Exception | Illegal instruction | `0x00000002` |
| Exception | Instruction address misaligned | `0x00000000` |
| Exception | Environment call from U-mode (`ECALL`) | `0x00000008` |
| Exception | Environment call from M-mode (`ECALL`) | `0x0000000B` |
| Exception | Breakpoint (`EBREAK`) | `0x00000003` |
| Exception | Load address misaligned | `0x00000004` |
| Exception | Store address misaligned | `0x00000006` |
| Exception | Load access fault | `0x00000005` |
| Exception | Store access fault | `0x00000007` |
| Interrupt | Machine external interrupt | `0x8000000B` |
| Interrupt | Machine software interrupt | `0x80000003` |
| Interrupt | Machine timer interrupt | `0x80000007` |

For certain exceptions, the processor writes additional information to `mtval`, as shown in the following table. For all other exceptions and interrupts, the processor writes zero to `mtval`.

| Exception | `mtval` |
| --- | --- |
| Instruction access fault | Address of the faulting instruction |
| Illegal instruction | Binary encoding of the illegal instruction |
| Instruction address misaligned | Address of the misaligned instruction |
| Breakpoint (`EBREAK`) | Address of the `EBREAK` instruction |
| Load address misaligned | Address of the misaligned memory read |
| Store address misaligned | Address of the misaligned memory write |
| Load access fault | Address of the faulting memory read |
| Store access fault | Address of the faulting memory write |

</br>