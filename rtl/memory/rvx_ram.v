// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

module rvx_ram #(

    // Size of the memory in bytes
    parameter SIZE_IN_BYTES = 8192,

    // Path to the file with program and data
    parameter BOOT_IMAGE_PATH = "",

    // Base address of the memory
    parameter BASE_ADDRESS = 32'h00000000

) (

    // Global signals
    input wire clock,
    input wire reset_n,

    // Port 0 (read-only)
    input  wire [31:0] port0_address,
    output reg  [31:0] port0_rdata,
    input  wire        port0_rrequest,
    output reg         port0_rresponse,
    output reg         port0_rerror,

    // Port 1 (read/write)
    input  wire [31:0] port1_address,
    output reg  [31:0] port1_rdata,
    input  wire        port1_rrequest,
    output reg         port1_rresponse,
    output reg         port1_rerror,
    input  wire [31:0] port1_wdata,
    input  wire [ 3:0] port1_wstrobe,
    input  wire        port1_wrequest,
    output reg         port1_wresponse,
    output reg         port1_werror

);

  localparam NUM_WORDS = SIZE_IN_BYTES / 4;

  reg  [31:0] ram [BASE_ADDRESS/4 : BASE_ADDRESS/4 + NUM_WORDS - 1];

  // verilator lint_off UNUSED
  wire [31:0] port0_effective_address;
  wire [31:0] port1_effective_address;
  // verilator lint_on UNUSED

  wire        port0_invalid_address;
  wire        port1_invalid_address;

  // verilog_format: off
  // verilator lint_off UNSIGNED
  assign port0_invalid_address = ($unsigned(port0_address) >= $unsigned(SIZE_IN_BYTES + BASE_ADDRESS)) |
                                 ($unsigned(port0_address) <  $unsigned(BASE_ADDRESS));
  assign port1_invalid_address = ($unsigned(port1_address) >= $unsigned(SIZE_IN_BYTES + BASE_ADDRESS)) |
                                 ($unsigned(port1_address) <  $unsigned(BASE_ADDRESS));
  // verilator lint_on UNSIGNED
  // verilog_format: on

  integer i;
  initial begin
    for (i = BASE_ADDRESS/4; i < BASE_ADDRESS/4 + NUM_WORDS; i = i + 1) ram[i] = 32'h00000000;
    if (BOOT_IMAGE_PATH != "") $readmemh(BOOT_IMAGE_PATH, ram);
  end

  assign port0_effective_address = $unsigned(port0_address[31:0]) >> 2;
  assign port1_effective_address = $unsigned(port1_address[31:0]) >> 2;

  always @(posedge clock) begin
    if (!reset_n) begin
      port0_rdata <= 32'h00000000;
      port0_rresponse <= 1'b0;
      port0_rerror <= 1'b0;
    end
    else if(port0_rrequest && !port0_invalid_address) begin
      port0_rdata <= ram[port0_effective_address];
      port0_rresponse <= 1'b1;
      port0_rerror <= 1'b0;
    end
    else begin
      port0_rdata <= 32'h00000000;
      port0_rresponse <= port0_rrequest;
      port0_rerror <= port0_rrequest;
    end
    if (!reset_n) begin
      port1_rdata <= 32'h00000000;
      port1_rresponse <= 1'b0;
      port1_rerror <= 1'b0;
    end
    else if(port1_rrequest && !port1_invalid_address) begin
      port1_rdata <= ram[port1_effective_address];
      port1_rresponse <= 1'b1;
      port1_rerror <= 1'b0;
    end
    else begin
      port1_rdata <= 32'h00000000;
      port1_rresponse <= port1_rrequest;
      port1_rerror <= port1_rrequest;
    end
  end

  always @(posedge clock) begin
    if (port1_wrequest && !port1_invalid_address) begin
      port1_wresponse <= 1'b1;
      port1_werror <= 1'b0;
      if (port1_wstrobe[0]) ram[port1_effective_address][7:0] <= port1_wdata[7:0];
      if (port1_wstrobe[1]) ram[port1_effective_address][15:8] <= port1_wdata[15:8];
      if (port1_wstrobe[2]) ram[port1_effective_address][23:16] <= port1_wdata[23:16];
      if (port1_wstrobe[3]) ram[port1_effective_address][31:24] <= port1_wdata[31:24];
    end
    else begin
      port1_wresponse <= port1_wrequest;
      port1_werror <= port1_wrequest;
    end
  end

endmodule
