// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

module rvx_interconnect #(

    // Number of connected peripheral devices
    parameter NUM_PERIPHERALS = 1,

    // Base addresses for the the peripheral devices
    parameter [NUM_PERIPHERALS*32-1:0] BASE_ADDRESSES = 0,

    // Region sizes for the peripheral devices
    parameter [NUM_PERIPHERALS*32-1:0] REGION_SIZES = 0

) (

    // Global signals
    input wire clock,
    input wire reset_n,

    // Connections with the device controlling the interconnect (RVX Core)
    input  wire [31:0] controller_address,
    output reg  [31:0] controller_rdata,
    input  wire        controller_rrequest,
    output reg         controller_rresponse,
    output reg         controller_rerror,
    input  wire [31:0] controller_wdata,
    input  wire [ 3:0] controller_wstrobe,
    input  wire        controller_wrequest,
    output reg         controller_wresponse,
    output reg         controller_werror,

    // Connections with the controlled peripheral devices
    output wire [                  31:0] peripheral_address,
    input  wire [NUM_PERIPHERALS*32-1:0] peripheral_rdata,
    output wire [   NUM_PERIPHERALS-1:0] peripheral_rrequest,
    input  wire [   NUM_PERIPHERALS-1:0] peripheral_rresponse,
    input  wire [   NUM_PERIPHERALS-1:0] peripheral_rerror,
    output wire [                  31:0] peripheral_wdata,
    output wire [                   3:0] peripheral_wstrobe,
    output wire [   NUM_PERIPHERALS-1:0] peripheral_wrequest,
    input  wire [   NUM_PERIPHERALS-1:0] peripheral_wresponse,
    input  wire [   NUM_PERIPHERALS-1:0] peripheral_werror

);

  reg [NUM_PERIPHERALS-1:0] peripheral_sel;
  reg [NUM_PERIPHERALS-1:0] peripheral_rsel_reg;
  reg [NUM_PERIPHERALS-1:0] peripheral_wsel_reg;
  reg                       rejected_read;
  reg                       rejected_write;

  // Read/write request signals
  // ---------------------------------------------------------------------------

  assign peripheral_address  = controller_address;
  assign peripheral_rrequest = peripheral_sel & {NUM_PERIPHERALS{controller_rrequest}};
  assign peripheral_wdata    = controller_wdata;
  assign peripheral_wstrobe  = controller_wstrobe;
  assign peripheral_wrequest = peripheral_sel & {NUM_PERIPHERALS{controller_wrequest}};

  // Selecting the peripheral based on the address provided by the controller
  // ---------------------------------------------------------------------------

  integer i;
  always @(*) begin
    for (i = 0; i < NUM_PERIPHERALS; i = i + 1) begin
      // Compare addresses per peripheral and set selection signal accordingly
      if ((controller_address >= BASE_ADDRESSES[i*32+:32]) &&
          (controller_address < (BASE_ADDRESSES[i*32+:32] + REGION_SIZES[i*32+:32])))
        peripheral_sel[i] = 1'b1;
      else peripheral_sel[i] = 1'b0;
    end
  end

  // Registering the peripheral selection to align with read/write responses
  // ---------------------------------------------------------------------------

  always @(posedge clock) begin
    if (!reset_n) begin
      peripheral_rsel_reg <= {NUM_PERIPHERALS{1'b0}};
      peripheral_wsel_reg <= {NUM_PERIPHERALS{1'b0}};
      rejected_read       <= 1'b0;
      rejected_write      <= 1'b0;
    end
    else begin
      peripheral_rsel_reg <= peripheral_rrequest;
      peripheral_wsel_reg <= peripheral_wrequest;
      // Requests to unmapped addresses complete with the default response.
      rejected_read       <= controller_rrequest && !(|peripheral_rrequest);
      rejected_write      <= controller_wrequest && !(|peripheral_wrequest);
    end
  end

  // Read and write response multiplexing logic
  // ---------------------------------------------------------------------------

  integer j;
  always @(*) begin
    controller_rdata     = 32'b0;
    controller_rresponse = 1'b1;
    controller_wresponse = 1'b1;
    controller_rerror    = rejected_read;
    controller_werror    = rejected_write;
    for (j = 0; j < NUM_PERIPHERALS; j = j + 1) begin
      if (peripheral_rsel_reg[j]) begin
        controller_rdata     = peripheral_rdata[j*32+:32];
        controller_rresponse = peripheral_rresponse[j];
        controller_rerror    = peripheral_rresponse[j] && peripheral_rerror[j];
      end
      if (peripheral_wsel_reg[j]) begin
        controller_wresponse = peripheral_wresponse[j];
        controller_werror    = peripheral_wresponse[j] && peripheral_werror[j];
      end
    end
  end

endmodule
