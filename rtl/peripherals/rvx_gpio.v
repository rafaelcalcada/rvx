// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

`include "rvx_constants.vh"

module rvx_gpio #(

    parameter PIN_COUNT = 1

) (

    // Global signals
    input wire clock,
    input wire reset_n,

    // Register read/write
    input  wire [          4:0] rw_address,
    output reg  [         31:0] read_data,
    input  wire                 read_request,
    output reg                  read_response,
    output reg                  read_error,
    input  wire [PIN_COUNT-1:0] write_data,
    input  wire [          3:0] write_strobe,
    input  wire                 write_request,
    output reg                  write_response,
    output reg                  write_error,

    // GPIO signals
    input  wire [PIN_COUNT-1:0] gpio_input,
    output reg  [PIN_COUNT-1:0] gpio_output_enable,
    output reg  [PIN_COUNT-1:0] gpio_output

);

  // Register read logic
  // ---------------------------------------------------------------------------

  always @(posedge clock) begin
    read_error <= reset_n && read_request && rw_address[1:0] != 2'b00;
    if (!reset_n || !read_request) begin
      read_response <= 1'b0;
      read_data     <= 32'h00000000;
    end
    else if (read_request == 1'b1) begin
      read_response <= 1'b1;
      case (rw_address[4:0])
        `RVX_GPIO_READ_REG_ADDR: begin
          read_data <= {
            {32 - PIN_COUNT{1'b0}}, (gpio_output_enable & gpio_output) | (~gpio_output_enable & gpio_input)
          };
        end
        `RVX_GPIO_OUTPUT_ENABLE_REG_ADDR: read_data <= {{32 - PIN_COUNT{1'b0}}, gpio_output_enable};
        `RVX_GPIO_OUTPUT_REG_ADDR:        read_data <= {{32 - PIN_COUNT{1'b0}}, gpio_output};
        default:                          read_data <= 32'h00000000;
      endcase
    end
  end

  // Register write logic
  // ---------------------------------------------------------------------------

  wire valid_write_request = write_request && rw_address[1:0] == 2'b00 && write_strobe == 4'b1111;

  always @(posedge clock) begin
    write_response <= reset_n && write_request;
    write_error    <= reset_n && write_request && !valid_write_request;
    if (!reset_n) begin
      gpio_output_enable <= {PIN_COUNT{1'b0}};
      gpio_output        <= {PIN_COUNT{1'b0}};
    end
    else if (valid_write_request == 1'b1) begin
      case (rw_address[4:0])
        `RVX_GPIO_OUTPUT_ENABLE_REG_ADDR: gpio_output_enable <= write_data[0+:PIN_COUNT];
        `RVX_GPIO_OUTPUT_REG_ADDR:        gpio_output <= write_data[0+:PIN_COUNT];
        `RVX_GPIO_CLEAR_REG_ADDR:         gpio_output <= gpio_output & ~write_data[0+:PIN_COUNT];
        `RVX_GPIO_SET_REG_ADDR:           gpio_output <= gpio_output | write_data[0+:PIN_COUNT];
        default:                          ;
      endcase
    end
  end

endmodule
