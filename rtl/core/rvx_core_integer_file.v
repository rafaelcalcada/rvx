// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

`include "rvx_constants.vh"

module rvx_core_integer_file #(

    parameter ENABLE_E = 0,

    localparam INTEGER_FILE_ADDRESS_LENGTH = ENABLE_E ? 4 : 5

) (

    // Global signals
    input wire clock,
    input wire clock_enable,
    input wire reset_n,

    // Read port 1
    input  wire [INTEGER_FILE_ADDRESS_LENGTH-1:0] rs1_address_s1,
    output wire [31:0] rs1_data_s1,

    // Read port 2
    input  wire [INTEGER_FILE_ADDRESS_LENGTH-1:0] rs2_address_s1,
    output wire [31:0] rs2_data_s1,

    // Write port
    input wire [INTEGER_FILE_ADDRESS_LENGTH-1:0] rd_address_s2,
    input wire [31:0] rd_data_s2,
    input wire        write_request_s2

);

  // verilog_format: off
  integer i;
  localparam INTEGER_FILE_LENGTH = 2**INTEGER_FILE_ADDRESS_LENGTH;
  reg [31:0] integer_file [INTEGER_FILE_LENGTH-1:1];
  // verilog_format: on

  wire [INTEGER_FILE_ADDRESS_LENGTH-1:0] rs1_address = rs1_address_s1[INTEGER_FILE_ADDRESS_LENGTH-1:0];
  wire [INTEGER_FILE_ADDRESS_LENGTH-1:0] rs2_address = rs2_address_s1[INTEGER_FILE_ADDRESS_LENGTH-1:0];
  wire [INTEGER_FILE_ADDRESS_LENGTH-1:0] rd_address = rd_address_s2[INTEGER_FILE_ADDRESS_LENGTH-1:0];

  // x0 is hard-wired to zero in RISC-V and must never be written.
  wire        write_enable = clock_enable & write_request_s2 & (rd_address_s2 != {INTEGER_FILE_ADDRESS_LENGTH{1'b0}});
  wire        forward_rs1 = rs1_address == rd_address && write_enable;
  wire        forward_rs2 = rs2_address == rd_address && write_enable;
  wire [31:0] rs1_mux = forward_rs1 ? rd_data_s2 : integer_file[rs1_address];
  wire [31:0] rs2_mux = forward_rs2 ? rd_data_s2 : integer_file[rs2_address];

  assign rs1_data_s1 = rs1_address == {INTEGER_FILE_ADDRESS_LENGTH{1'b0}} ? 32'h00000000 : rs1_mux;
  assign rs2_data_s1 = rs2_address == {INTEGER_FILE_ADDRESS_LENGTH{1'b0}} ? 32'h00000000 : rs2_mux;

  always @(posedge clock) begin
    if (!reset_n) begin
      for (i = 1; i < INTEGER_FILE_LENGTH; i = i + 1) begin
        integer_file[i] <= 32'h00000000;
      end
    end
    else if (write_enable) begin
      integer_file[rd_address] <= rd_data_s2;
    end
  end

endmodule
