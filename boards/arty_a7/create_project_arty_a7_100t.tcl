cd [file normalize [file dirname [info script]]]
create_project rvx_arty_a7_100t ./rvx_arty_a7_100t -part xc7a100ticsg324-1L -force

set_msg_config -suppress -id {Synth 8-7080}
set_msg_config -suppress -id {Power 33-332}
set_msg_config -suppress -id {Pwropt 34-321}
set_msg_config -suppress -id {Synth 8-6841}
set_msg_config -suppress -id {Netlist 29-101}
set_msg_config -suppress -id {Device 21-9320}
set_msg_config -suppress -id {Device 21-2174}
set_msg_config -suppress -id {filemgmt 56-199}

set_property simulator_language Verilog [current_project]

add_files -fileset constrs_1 -norecurse { ./rvx_arty_a7_constraints.xdc }
add_files -norecurse { rvx_arty_a7.v }
add_files -norecurse { ../../rtl/rvx_constants.vh }
add_files -norecurse { ../../rtl/rvx.v }
add_files -norecurse { ../../rtl/core/rvx_core.v }
add_files -norecurse { ../../rtl/core/rvx_core_address_gen.v }
add_files -norecurse { ../../rtl/core/rvx_core_alu.v }
add_files -norecurse { ../../rtl/core/rvx_core_branch.v }
add_files -norecurse { ../../rtl/core/rvx_core_bus_controller.v }
add_files -norecurse { ../../rtl/core/rvx_core_csr_file.v }
add_files -norecurse { ../../rtl/core/rvx_core_decoder.v }
add_files -norecurse { ../../rtl/core/rvx_core_decompressor.v }
add_files -norecurse { ../../rtl/core/rvx_core_divider.v }
add_files -norecurse { ../../rtl/core/rvx_core_immediate_gen.v }
add_files -norecurse { ../../rtl/core/rvx_core_integer_file.v }
add_files -norecurse { ../../rtl/core/rvx_core_load_unit.v }
add_files -norecurse { ../../rtl/core/rvx_core_multiplier.v }
add_files -norecurse { ../../rtl/core/rvx_core_pc_gen.v }
add_files -norecurse { ../../rtl/core/rvx_core_state.v }
add_files -norecurse { ../../rtl/core/rvx_core_store_unit.v }
add_files -norecurse { ../../rtl/core/rvx_core_trap.v }
add_files -norecurse { ../../rtl/interconnect/rvx_interconnect.v }
add_files -norecurse { ../../rtl/memory/rvx_ram.v }
add_files -norecurse { ../../rtl/memory/rvx_bootloader_rom.v }
add_files -norecurse { ../../rtl/peripherals/rvx_i2c.v }
add_files -norecurse { ../../rtl/peripherals/rvx_gpio.v }
add_files -norecurse { ../../rtl/peripherals/rvx_timer.v }
add_files -norecurse { ../../rtl/peripherals/rvx_spi.v }
add_files -norecurse { ../../rtl/peripherals/rvx_uart.v }
add_files -norecurse { ../../rtl/peripherals/rvx_plic.v }
add_files -norecurse { ../../rtl/peripherals/rvx_software_irq.v }

if { [file exists ../../examples/hello_world/build/rvx_hello_world_example.mem] } {
    add_files -norecurse { ../../examples/hello_world/build/rvx_hello_world_example.mem }
    set_property file_type {Memory File} [get_files ../../examples/hello_world/build/rvx_hello_world_example.mem]
}

if { [file exists ../../examples/uart/build/rvx_uart_example.mem] } {
    add_files -norecurse { ../../examples/uart/build/rvx_uart_example.mem }
    set_property file_type {Memory File} [get_files ../../examples/uart/build/rvx_uart_example.mem]
}

if { [file exists ../../examples/spi/build/rvx_spi_example.mem] } {
    add_files -norecurse { ../../examples/spi/build/rvx_spi_example.mem }
    set_property file_type {Memory File} [get_files ../../examples/spi/build/rvx_spi_example.mem]
}

if { [file exists ../../examples/gpio/build/rvx_gpio_example.mem] } {
    add_files -norecurse { ../../examples/gpio/build/rvx_gpio_example.mem }
    set_property file_type {Memory File} [get_files ../../examples/gpio/build/rvx_gpio_example.mem]
}

if { [file exists ../../examples/timer/build/rvx_timer_example.mem] } {
    add_files -norecurse { ../../examples/timer/build/rvx_timer_example.mem }
    set_property file_type {Memory File} [get_files ../../examples/timer/build/rvx_timer_example.mem]
}

if { [file exists ../../examples/freertos/build/rvx_freertos_example.mem] } {
    add_files -norecurse { ../../examples/freertos/build/rvx_freertos_example.mem }
    set_property file_type {Memory File} [get_files ../../examples/freertos/build/rvx_freertos_example.mem]
}

if { [file exists ../../examples/i2c/build/rvx_i2c_example.mem] } {
    add_files -norecurse { ../../examples/i2c/build/rvx_i2c_example.mem }
    set_property file_type {Memory File} [get_files ../../examples/i2c/build/rvx_i2c_example.mem]
}