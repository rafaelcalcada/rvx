// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

module rvx_software_irq (

    input wire clock,
    input wire reset_n,

    // Single-register interface: only bit 0 of the low byte is writable.
    output reg  [31:0] read_data,
    input  wire        read_request,
    output reg         read_response,
    input  wire        write_data,
    input  wire        write_strobe,
    input  wire        write_request,
    output reg         write_response,

    output reg software_irq

);

  always @(posedge clock) begin
    if (!reset_n) begin
      read_data      <= 32'b0;
      read_response  <= 1'b0;
      write_response <= 1'b0;
      software_irq   <= 1'b0;
    end
    else begin
      read_data      <= read_request ? {31'b0, software_irq} : 32'b0;
      read_response  <= read_request;
      write_response <= write_request;
      if (write_request && write_strobe) software_irq <= write_data;
    end
  end

endmodule
