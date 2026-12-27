// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

module rvx_software_irq (

    input wire clock,
    input wire reset_n,

    // Single-register interface: only bit 0 of the low byte is writable.
    input  wire [ 1:0] rw_address,
    output reg  [31:0] read_data,
    input  wire        read_request,
    output reg         read_response,
    output reg         read_error,
    input  wire        write_data,
    input  wire [ 3:0] write_strobe,
    input  wire        write_request,
    output reg         write_response,
    output reg         write_error,

    output reg software_irq

);

  wire word_aligned        = rw_address == 2'b00;
  wire valid_write_strobe  = write_strobe == 4'b0001 || write_strobe == 4'b0011 || write_strobe == 4'b1111;
  wire valid_write_request = write_request && word_aligned && valid_write_strobe;

  always @(posedge clock) begin
    if (!reset_n) begin
      read_data      <= 32'b0;
      read_response  <= 1'b0;
      read_error     <= 1'b0;
      write_response <= 1'b0;
      write_error    <= 1'b0;
      software_irq   <= 1'b0;
    end
    else begin
      read_data      <= read_request && word_aligned ? {31'b0, software_irq} : 32'b0;
      read_response  <= read_request;
      read_error     <= read_request && !word_aligned;
      write_response <= write_request;
      write_error    <= write_request && !valid_write_request;
      if (valid_write_request) software_irq <= write_data;
    end
  end

endmodule
