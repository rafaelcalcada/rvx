#

<p align="center"><img src="images/rvx_logo.png" width="150"/></p>
<p align="center"><strong>Open-Source RISC-V Microcontroller IP</strong></p>

### What Is RVX?

RVX is an open-source, configurable RISC-V microcontroller IP core written in Verilog and designed for integration into FPGA and ASIC designs.

It combines a 32-bit RISC-V processor, on-chip memory, peripherals, and a bootloader into a single hardware IP. Together with its software development kit (SDK) and development tools, RVX provides a complete platform for integrating embedded processing capabilities into custom hardware designs.

RVX is suitable for a wide range of applications, including Internet of Things (IoT) devices, robotics, industrial automation, and embedded control systems.

### Features

- **Processor** — RV32I or RV32E with Zicsr and optional C, M, and Zmmul extensions.
- **Memory** — Configurable tightly coupled RAM and internal bootloader ROM.
- **Peripherals** — UART, SPI, I2C, timer, and 1 to 32 configurable GPIO pins.
- **Interrupts** — Machine external interrupts through the PLIC and direct timer and software interrupts.
- **Boot** — Boot from external SPI flash or preinitialized RAM.
- **Software** — Bare-metal and FreeRTOS application support.
- **SDK** — Peripheral drivers, startup code, linker scripts, CMake integration, and boot image generation.
- **Verification** — Automated hardware and software tests using Verilator and GitHub Actions.
- **FPGA reference designs** — Digilent Arty A7-35T, Arty A7-100T, and Cmod A7.

### License

RVX is free and open source, distributed under the [MIT License][2].

[1]: https://github.com/rafaelcalcada/rvx-sdk
[2]: https://github.com/rafaelcalcada/rvx/blob/main/LICENSE

<br/>
<br/>