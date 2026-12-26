<p align="center"><img src="docs/source/images/rvx_logo.png" width="100" alt="RVX"/></p>
<p align="center"><strong>Open-Source RISC-V Microcontroller IP</strong></p>
<p align="center"><a href="https://github.com/rafaelcalcada/rvx/actions/workflows/tests.yml"><img src="https://github.com/rafaelcalcada/rvx/actions/workflows/tests.yml/badge.svg" alt="RVX Tests"/></a></p>
<p align="center">
  <a href="https://rafaelcalcada.github.io/rvx/">Documentation</a> ·
  <a href="https://github.com/rafaelcalcada/rvx-sdk">SDK</a> ·
  <a href="examples">Examples</a>
</p>

### What Is RVX?

RVX is an open-source, configurable RISC-V microcontroller IP core written in Verilog and designed for integration into FPGA and ASIC designs.

It combines a 32-bit RISC-V processor, on-chip memory, peripherals, and a bootloader into a single hardware IP. Together with its software development kit (SDK) and development tools, RVX provides a complete platform for integrating embedded processing capabilities into custom hardware designs.

RVX is suitable for a wide range of applications, including Internet of Things (IoT) devices, robotics, industrial automation, and embedded control systems.

### Features

- **Processor** — RV32I or RV32E with Zicsr and optional C, M, and Zmmul extensions.
- **Memory** — Configurable tightly coupled RAM and internal bootloader ROM.
- **Peripherals** — UART, SPI, I2C, timer, and 1 to 32 configurable GPIO pins.
- **Boot** — Boot from external SPI flash or preinitialized RAM.
- **Software** — Bare-metal and FreeRTOS application support.
- **SDK** — Peripheral drivers, startup code, linker scripts, CMake integration, and boot image generation.
- **Verification** — Automated hardware and software tests using Verilator and GitHub Actions.
- **FPGA reference designs** — Digilent Arty A7-35T, Arty A7-100T, and Cmod A7.

### Architecture

RVX uses separate instruction and data interconnects to connect the processor to on-chip memory and memory-mapped peripherals. The amount of RAM, number of GPIO pins, and optional RISC-V extensions can be configured at synthesis time.

<p align="center"><img src="docs/source/images/rvx_architecture.svg" width="90%" alt="RVX hardware architecture"/></p>

At reset, the internal bootloader checks for a boot image in external SPI flash. If a valid image is found, the application is copied to RAM and executed. Otherwise, the bootloader checks for a preloaded RAM image. Applications execute from internal RAM in both cases.

### Performance

The table below shows CoreMark performance for the supported RISC-V instruction set configurations.

| Configuration | RV32I CoreMark/MHz | RV32E CoreMark/MHz |
| --- | ---: | ---: |
| Base | 1.37 (`rv32i_zicsr`) | 1.13 (`rv32e_zicsr`) |
| Compressed | 1.35 (`rv32ic_zicsr`) | 1.12 (`rv32ec_zicsr`) |
| Zmmul | 3.49 (`rv32i_zicsr_zmmul`) | 3.37 (`rv32e_zicsr_zmmul`) |
| Compressed + Zmmul | 3.40 (`rv32ic_zicsr_zmmul`) | 3.25 (`rv32ec_zicsr_zmmul`) |
| M | 3.49 (`rv32im_zicsr`) | 3.37 (`rv32em_zicsr`) |
| Compressed + M | 3.40 (`rv32imc_zicsr`) | 3.25 (`rv32emc_zicsr`) |

Benchmark configuration: 64 KiB of firmware memory, 12 MHz system clock, and the RISC-V GNU Toolchain with `-O2` and the corresponding `-march` option. RV32I builds use `-mabi=ilp32`; RV32E builds use `-mabi=ilp32e`.

To reproduce the results from the RVX development environment:

```sh
make -C tests/coremark full
```

See the [CoreMark benchmark](tests/coremark) for the benchmark configuration and instructions.

### Getting Started

The easiest way to get started with RVX is to run the *Hello World* application on one of the supported FPGA boards. RVX provides reference designs for the following Digilent boards using AMD Vivado:

| FPGA board | Vivado project script | System clock |
| --- | --- | ---: |
| Arty A7-35T | [create_project_arty_a7_35t.tcl](boards/arty_a7/create_project_arty_a7_35t.tcl) | 50 MHz |
| Arty A7-100T | [create_project_arty_a7_100t.tcl](boards/arty_a7/create_project_arty_a7_100t.tcl) | 50 MHz |
| Cmod A7 | [create_project_cmod_a7.tcl](boards/cmod_a7/create_project_cmod_a7.tcl) | 12 MHz |

If you are targeting a different FPGA board or using a different toolchain, the [Integration Guide][integration-guide] provides step-by-step instructions for integrating RVX into your own hardware design and running the *Hello World* application.

#### Prepare the Development Environment

Clone the RVX repository, including the SDK submodule:

```sh
git clone --recurse-submodules https://github.com/rafaelcalcada/rvx.git
cd rvx
```

RVX provides a Docker image containing the tools required to build the example applications. With [Docker](https://www.docker.com/) installed and running, start the development container from the repository root:

```sh
docker run --rm -it \
    -v "$(pwd):/workspaces/rvx" \
    -w /workspaces/rvx \
    rafaelcalcada/rvx:latest bash
```

The repository is mounted inside the container, allowing build artifacts and source code changes to be shared with the host machine.

Alternatively, follow the [Developer Guide][developer-guide] to set up the software development tools on your host machine.

#### Build the Application

Before building the application, set `clock_frequency` in [`rvx_hello_world_example.c`](examples/hello_world/rvx_hello_world_example.c) to match the system clock frequency of your FPGA board:

- Arty A7: `50000000U` (50 MHz).
- Cmod A7: `12000000U` (12 MHz, the default value).

Build the application by running the following command from the repository root:

```sh
make -C examples/hello_world
```

The build generates a memory initialization file (`.mem`), which is used by the FPGA reference designs to preload the application into RVX's internal RAM.

If you are using the development container, you can now exit it:

```sh
exit
```

The generated files remain available on your host machine.

#### Program the FPGA

1. Open Vivado on your host machine and select **Tools > Run Tcl Script**.
2. Select the project creation script corresponding to your FPGA board.
   - Arty A7-35T: [`create_project_arty_a7_35t.tcl`](boards/arty_a7/create_project_arty_a7_35t.tcl)
   - Arty A7-100T: [`create_project_arty_a7_100t.tcl`](boards/arty_a7/create_project_arty_a7_100t.tcl)
   - Cmod A7: [`create_project_cmod_a7.tcl`](boards/cmod_a7/create_project_cmod_a7.tcl)
3. Generate the bitstream by clicking **Generate Bitstream**.
4. Connect your FPGA board and program it using the Vivado Hardware Manager.
5. Open a serial terminal configured for 9600 baud, 8 data bits, no parity, and one stop bit (8N1).
6. Press BTN0 to reset RVX.

The following message should appear in the serial terminal:

```text
Hello World, RVX!
```

You can now explore the other [example applications](examples) or follow the [Developer Guide][developer-guide] to create your own application.

To integrate RVX into your own FPGA or ASIC design, follow the [Integration Guide][integration-guide].

### Examples

The repository includes firmware examples demonstrating the SDK and RVX peripherals.

| Example | Description |
| --- | --- |
| [Hello World](examples/hello_world) | Initialize RVX and print a message over UART. |
| [UART](examples/uart) | Serial communication. |
| [GPIO](examples/gpio) | General-purpose digital input and output. |
| [SPI](examples/spi) | Communication with SPI devices. |
| [I2C](examples/i2c) | Communication with I2C devices. |
| [Timer](examples/timer) | Use of the hardware timer. |
| [FreeRTOS](examples/freertos) | Real-time operating system integration. |

### Documentation

The [RVX documentation][documentation] provides guides for software development and hardware integration:

- [Developer Guide][developer-guide] — Set up the development environment, create an application using the SDK, and generate boot images.
- [Integration Guide][integration-guide] — Add RVX to a hardware design, configure its features, connect peripheral interfaces, boot from SPI flash, and adapt the design for ASIC implementation.

The [RVX SDK repository](https://github.com/rafaelcalcada/rvx-sdk) contains the software development kit.

### Verification

RVX includes an automated verification suite covering the processor instruction set, RTL modules and peripherals, SDK functionality, and CoreMark performance. The suite runs through GitHub Actions on every push.

To run the tests locally from the RVX development environment:

```sh
make -C tests
```

See the [tests directory](tests) for the verification sources and benchmark infrastructure.

### Contributing

Contributions, bug reports, and suggestions are welcome. See the [contribution guidelines](CONTRIBUTING.md) and [coding standards](CODING_STANDARDS.md) before submitting changes. To report an issue or suggest an improvement, use [GitHub Issues](https://github.com/rafaelcalcada/rvx/issues).

### License

RVX is distributed under the [MIT License](LICENSE).

[documentation]: https://rafaelcalcada.github.io/rvx/
[developer-guide]: https://rafaelcalcada.github.io/rvx/developer-guide/
[integration-guide]: https://rafaelcalcada.github.io/rvx/integration-guide/
