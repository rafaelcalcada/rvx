## Introduction

RVX is a microcontroller IP core designed for integration into FPGA and ASIC designs. This guide demonstrates how to incorporate RVX into a hardware project, configure its features, and connect its peripheral interfaces.

To illustrate the integration process, we will start with a simple FPGA design that runs a *Hello World* application and sends a message over UART. We will then explore how to extend the design with additional peripherals, boot from an external SPI flash memory, and adapt RVX for ASIC implementation.

## Add the Source Files

Before instantiating RVX in your design, you need to make its Verilog source files available to your hardware development tools. These files are located in the `rtl/` directory of the [RVX repository](https://github.com/rafaelcalcada/rvx).

To get started, open a terminal in your hardware project directory and clone the repository:

```bash
git clone https://github.com/rafaelcalcada/rvx.git
```

Add all Verilog (`.v`) files from `rvx/rtl/` and its subdirectories to your project's design sources. Also, add `rvx/rtl/` to the Verilog include search path so that your tools can locate the `rvx_constants.vh` header file.

The [FPGA reference designs](https://github.com/rafaelcalcada/rvx/tree/main/boards) provide practical examples of how to organize the RTL sources and configure a hardware project. They can serve as a reference even if you are targeting a different FPGA or using different design tools.

## Instantiate RVX

Once the source files have been added to your project, instantiate the `rvx` module in your hardware design. The following template shows a minimal FPGA design that exposes only the clock, reset, and UART signals. Save it as `my_top.v` or adapt the RVX instance to your existing top-level module.

```verilog title="my_top.v"
module my_top (
    input  wire clock,
    input  wire reset_n,
    input  wire uart_rx,
    output wire uart_tx
);

    rvx #(
        .RAM_SIZE_IN_BYTES (8192),
        .BOOT_IMAGE_PATH   ("rvx_hello_world.mem"),
        .GPIO_PIN_COUNT    (1),
        .ENABLE_E          (0),
        .ENABLE_C          (0),
        .ENABLE_M          (0),
        .ENABLE_ZMMUL      (0)
    ) rvx_instance (
        .clock              (clock),
        .reset_n            (reset_n),
        .uart_rx            (uart_rx),
        .uart_tx            (uart_tx),
        .gpio_input         (1'b0),
        .gpio_output_enable (),
        .gpio_output        (),
        .spi_sclk           (),
        .spi_mosi           (),
        .spi_miso           (1'b1),
        .spi_cs             (),
        .i2c_sda_input      (1'b1),
        .i2c_scl_input      (1'b1),
        .i2c_sda_output     (),
        .i2c_scl_output     ()
    );

endmodule
```

The parameters of the `rvx` module allow you to customize the hardware at synthesis time. The table below describes the available parameters and their default values. The instantiation above uses these defaults, except for `BOOT_IMAGE_PATH`.

| Parameter | Default | Description |
| --- | --- | --- |
| `RAM_SIZE_IN_BYTES` | `8192` | Size of the internal RAM in bytes (8 KiB by default). |
| `BOOT_IMAGE_PATH` | `""` | Path to a `.mem` file used to initialize RAM during simulation or FPGA configuration. An empty string disables initialization from a file. |
| `GPIO_PIN_COUNT` | `1` | Number of general-purpose input/output (GPIO) pins, from 1 to 32. |
| `ENABLE_E` | `0` | Set to `1` to enable the RISC-V E base ISA, which provides 16 general-purpose registers instead of 32, and uses the `ilp32e` ABI. |
| `ENABLE_C` | `0` | Set to `1` to enable the RISC-V compressed instruction extension, which can reduce application code size. |
| `ENABLE_M` | `0` | Set to `1` to enable integer multiplication, division, and remainder instructions in hardware. |
| `ENABLE_ZMMUL` | `0` | Set to `1` to enable integer multiplication without a hardware divider. |

RVX uses RV32I by default. Set `ENABLE_E=1` to use RV32E instead. Both configurations include Zicsr for access to control and status registers. C, M, and Zmmul are optional. With `ENABLE_M=1`, hardware multiplication is available regardless of the value of `ENABLE_ZMMUL`.

Choose a positive RAM size that is a multiple of four bytes and fits the available memory resources of your target device. RAM starts at address `0x00001000` and must not extend into the peripheral address space, which begins at `0x40000000`. For the first implementation, keep the 8 KiB configuration shown above.

Unused peripheral inputs are tied to defined logic levels, while unused outputs are left unconnected. Additional peripheral connections are covered in [Extend the Design](#extend-the-design).

The amount of RAM and the enabled instruction set extensions also determine how the software must be built. With the hardware configuration established, we can now prepare an application that matches it.

## Build the Application

To test the design, build the *Hello World* application described in the [Developer Guide][3]. The *Hello World* application is configured for the same hardware configuration used in the instantiation template above: 8 KiB of RAM and no optional ISA extensions. Therefore, you can build the application without changing its configuration.

The application assumes a system clock frequency of 12 MHz and configures the UART for 9600 baud. If your hardware operates at a different frequency, update `clock_frequency` in the application before building it. This setting must reflect the actual hardware clock frequency.

The build produces two boot images:

| File | Description |
| --- | --- |
| `rvx_hello_world.mem` | Initializes the internal RAM during simulation or FPGA configuration. |
| `rvx_hello_world.bin` | Contains the boot image to be programmed into an external SPI flash memory. |

For this example, use the `.mem` file specified by `BOOT_IMAGE_PATH`. Add it to your hardware project or adjust the parameter to point to its location, so that your simulation and synthesis tools can find it. Preloading RAM allows RVX to run the application without an external boot device.

If you later change the RAM size or enable optional ISA extensions, update the corresponding SDK settings and rebuild the application to match the new hardware configuration.

## Connect the I/O Signals

With the RVX instance configured and the boot image ready, connect the signals exposed by `my_top` to the rest of your hardware. Only a clock, a reset signal, and a UART connection are needed for this example.

### Clock and Reset

Connect `clock` to a stable clock source in your design and specify its period in the timing constraints. RVX operates from a single system clock supplied by the surrounding hardware.

The `reset_n` input is an active-low, synchronous reset. Hold it low for several rising clock edges at startup, then release it to allow RVX to begin executing instructions. If the reset signal comes from outside the clock domain, such as a push button, synchronize it to the system clock before connecting it to RVX.

### UART

In this example, the UART interface is used to send the *Hello World* message to a computer connected to RVX through a USB-to-UART bridge. Many FPGA boards include a built-in bridge, but you can also use an external USB-to-UART adapter. Successfully receiving the message on your computer provides a simple way to verify that the hardware integration and application are working as expected.

Connect `uart_tx` to the receive input of the adapter and `uart_rx` to its transmit output. If you use an external adapter, connect the grounds and check that the logic voltage levels are compatible.

For applications that only send messages, the receive connection is optional. In that case, tie `uart_rx` to `1'b1` instead of connecting it to an external signal.

## Run the Design on an FPGA

Once the clock, reset, and UART connections are in place, the design is ready for FPGA implementation. The procedure varies between devices and toolchains, but typically involves the following steps:

1. Make sure `my_top.v` and `rvx_hello_world.mem` are included in the FPGA project and select `my_top` as the top-level module (or use your existing top-level module).
2. Assign the clock, reset, and UART signals to the appropriate physical pins. Specify the clock period and I/O standards in the constraints file.
3. Run synthesis and implementation (place and route). Review the resource utilization and timing reports to ensure the design meets its timing requirements.
4. Generate the bitstream and program the FPGA.
5. Open a serial terminal at 9600 baud, with 8 data bits, no parity, and one stop bit (8N1), then reset RVX.

The following message should appear in the terminal:

```text
Hello World, RVX!
```

This confirms that RVX has booted the application and that the UART connection is working. If the terminal remains empty, try pressing the reset button again while keeping the serial terminal open. If the message still does not appear, check the reset signal, the system clock frequency, the UART pin assignments, and whether the memory initialization file was included in the bitstream.

When you modify the application, rebuild it and generate a new bitstream using the updated `.mem` file. Resetting RVX does not reload the file into RAM. For a way to update software without regenerating the bitstream, see [Boot from SPI Flash](#boot-from-spi-flash) below.

## Extend the Design

This minimal *Hello World* example leaves most of the RVX peripheral interfaces unused. You can now connect them to external devices or other parts of your hardware, depending on the needs of your application.

### Connect GPIO Pins

A GPIO pin can operate as either an input or an output. Although Verilog allows bidirectional ports to be declared using `inout`, implementing a bidirectional pin requires a tri-state buffer, whose implementation depends on the target FPGA or ASIC technology.

To keep RVX independent of the target technology, the GPIO interface separates the functionality of each bidirectional pin into three signals:

- `gpio_input`: allows RVX to read the logic level of the pin.
- `gpio_output`: carries the logic level that RVX intends to drive onto the pin.
- `gpio_output_enable`: controls whether the output driver is enabled or disabled, effectively selecting between input and output operation.

This separation leaves the implementation of the bidirectional pin to the hardware designer. It also allows GPIO signals to be connected directly to other hardware modules without requiring tri-state buffers.

To connect a GPIO to a physical bidirectional pin, add the following port to the `my_top` module:

```verilog
inout wire gpio
```

Next, declare three internal signals and add the following logic to the module:

```verilog
wire gpio_input;
wire gpio_output;
wire gpio_output_enable;

assign gpio = gpio_output_enable ? gpio_output : 1'bz;
assign gpio_input = gpio;
```

Update the GPIO port connections in the RVX instance:

```verilog
.gpio_input         (gpio_input),
.gpio_output        (gpio_output),
.gpio_output_enable (gpio_output_enable),
```

When `gpio_output_enable` is high, RVX drives the pin with the value of `gpio_output`. When it is low, the output driver enters a high-impedance state, allowing an external device to drive the pin. In both cases, `gpio_input` reflects the actual logic level of the physical pin.

The instantiation template provided earlier configures RVX with a single GPIO pin. If your design requires more pins, set `GPIO_PIN_COUNT` to the desired number and adjust the widths of the GPIO signals and the top-level port accordingly.

### Connect I2C Devices

The I2C interface uses two bidirectional lines: Serial Data (SDA) and Serial Clock (SCL). Both lines operate using open-drain signaling, meaning that devices can pull them low or release them, but must never actively drive them high. External pull-up resistors bring the lines high when no device is pulling them low.

Similar to the GPIO interface, RVX separates the input and output signals of each I2C line to remain independent of the target technology. The interface consists of four signals:

- `i2c_sda_input`: allows RVX to read the current logic level of SDA.
- `i2c_sda_output`: controls whether RVX pulls SDA low or releases it.
- `i2c_scl_input`: allows RVX to read the current logic level of SCL.
- `i2c_scl_output`: controls whether RVX pulls SCL low or releases it.

Unlike GPIO, the I2C interface does not require separate output-enable signals, since RVX only needs to choose between pulling a line low and releasing it.

To connect an I2C device, add the following bidirectional ports to the `my_top` module:

```verilog
inout wire i2c_sda,
inout wire i2c_scl
```

Next, declare two internal signals and add the following logic to implement the open-drain behavior:

```verilog
wire i2c_sda_output;
wire i2c_scl_output;

assign i2c_sda = i2c_sda_output ? 1'bz : 1'b0;
assign i2c_scl = i2c_scl_output ? 1'bz : 1'b0;
```

Update the I2C port connections in the RVX instance:

```verilog
.i2c_sda_input  (i2c_sda),
.i2c_scl_input  (i2c_scl),
.i2c_sda_output (i2c_sda_output),
.i2c_scl_output (i2c_scl_output),
```

When an output signal is low, RVX pulls the corresponding line low. When it is high, RVX releases the line, allowing the pull-up resistor to bring it high or another device on the bus to pull it low. The input signals allow RVX to read the actual logic level of both lines, regardless of whether RVX is driving or releasing them.

Make sure both SDA and SCL have suitable pull-up resistors. If you are targeting an FPGA, implement the open-drain logic at the top level of your design so that the synthesis tools can map it to the device's physical I/O buffers.

### Boot from SPI Flash

An external SPI flash memory allows you to update the application independently of the FPGA bitstream. At startup, the RVX bootloader reads the boot image from flash, copies the application into internal RAM, and transfers control to it.

Choose a flash memory that supports the standard read command (`0x03`) with 24-bit addressing. Connect `spi_sclk` to the flash clock, `spi_mosi` to its data input, `spi_miso` to its data output, and `spi_cs` to its active-low chip select.

Set `BOOT_IMAGE_PATH` to an empty string and program the application's `.bin` file at address `0x000000` of the flash memory. With the hardware configured and the flash programmed, reset RVX to boot the application.

The bootloader is stored in the internal read-only memory (ROM) and runs automatically after reset. It checks SPI flash first for an RVX boot image. If it finds one, it copies the application into RAM, starting at address `0x00001000`, and jumps to the application's entry point. Otherwise, it checks for a preloaded RAM image. This is why the initial example works without an external flash device, and why a valid flash image takes precedence over a preloaded one.

Use a boot image built for the configured RAM size and instruction set. The processor executes the application from RAM, not directly from SPI flash.

### Connect Custom Hardware

You do not need to modify RVX to communicate with other logic in your design. For example, GPIO outputs can control a hardware accelerator, while GPIO inputs can report its status to the application. Serial interfaces can also be used to exchange data with other modules.

If your application needs to access custom registers directly through memory addresses, you can extend the internal data interconnect. This is an advanced modification rather than a requirement for integrating RVX.

The [RTL source files][4] contain the implementation of the internal bus and its peripherals. The `rvx.v` top-level module defines the connections and address regions, and [`rvx_constants.vh`][5] defines register addresses. Use the existing peripherals as examples of how to connect a device and respond to bus requests.

## Integrate RVX into an ASIC

The same RTL can be used as a starting point for an ASIC design, but some aspects of the FPGA example need to be adapted to the target technology. In particular, memory initialization, physical I/O, and startup must be handled differently.

When preparing RVX for ASIC synthesis, consider the following:

- **Boot memory:** use an external boot source, such as SPI flash, and leave `BOOT_IMAGE_PATH` empty. Do not rely on Verilog RAM initialization to establish the contents of memory at power-on.
- **Memory implementation:** if the target technology provides SRAM or ROM macros, adapt the memory modules to use them. Preserve the boot ROM contents, the RAM's read-only instruction port and read/write data port, byte write enables, address mapping, and bus response timing.
- **Physical interfaces:** connect GPIO and I2C signals to suitable I/O pad cells. Preserve the open-drain behavior of I2C and adapt output-enable polarities to the pad library.
- **Clock, reset, and test:** provide the clock and reset circuitry, test infrastructure, and timing constraints required by the ASIC flow.

Verify the modified design in simulation, paying particular attention to the boot process and memory interfaces. The achievable clock frequency, area, and power consumption depend on the target technology and implementation tools.

For more applications to run on your hardware, explore the [RVX examples][6].

</br>

[1]: https://github.com/rafaelcalcada/rvx
[2]: https://github.com/rafaelcalcada/rvx/tree/main/boards
[3]: developer-guide.md
[4]: https://github.com/rafaelcalcada/rvx/tree/main/rtl
[5]: https://github.com/rafaelcalcada/rvx/blob/main/rtl/rvx_constants.vh
[6]: https://github.com/rafaelcalcada/rvx/tree/main/examples
