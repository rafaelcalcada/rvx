// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

`include "rvx_constants.vh"

module rvx_plic (

    // Global signals
    input wire clock,
    input wire reset_n,

    // IO interface
    input  wire [25:0] rw_address,
    output reg  [31:0] read_data,
    input  wire        read_request,
    output reg         read_response,
    output reg         read_error,
    input  wire [31:0] write_data,
    input  wire [ 3:0] write_strobe,
    input  wire        write_request,
    output reg         write_response,
    output reg         write_error,

    // Level-sensitive interrupt request lines for source IDs 1-16, mapped from plic_sources[0:15]
    input wire [15:0] plic_sources,

    // External interrupt notification (EIP) for context 0 (M-mode)
    output reg plic_irq

);

  // Signals and registers
  // ---------------------------------------------------------------------------

  // Register layout follows the RISC-V PLIC Specification v1.0.0. Bit N of the
  // pending and enable registers belongs to source ID N, and bit 0 (the
  // nonexistent source 0) is hardwired to zero.
  reg [3:0] priority_regs[1:16];
  reg [16:1] enable_reg;
  reg [3:0] threshold_reg;
  reg [16:1] pending_reg;

  // Gateway state: set when a request is forwarded to the PLIC core, cleared on
  // interrupt completion. No new request is forwarded while it is set.
  reg [16:1] gateway_busy;

  wire [16:1] enabled_pending = pending_reg & enable_reg;

  wire is_priority_reg_addr = rw_address[25:12] == 14'd0 && rw_address[1:0] == 2'b00;
  wire [9:0] priority_reg_index = rw_address[11:2];
  wire is_valid_priority_reg = is_priority_reg_addr && priority_reg_index >= 10'd1 && priority_reg_index <= 10'd16;
  wire is_claim_complete_addr = rw_address == `RVX_PLIC_CLAIM_COMPLETE_REG_ADDR;

  // Priority arbitration logic
  // ---------------------------------------------------------------------------

  integer i;
  reg [4:0] best_id;
  reg [3:0] best_priority;

  // Priority 0 never interrupts. Ties are broken in favor of the lowest ID.
  always @* begin
    best_id       = 5'd0;
    best_priority = 4'd0;
    for (i = 1; i <= 16; i = i + 1) begin
      if (enabled_pending[i] && priority_regs[i] > best_priority) begin
        best_id       = i[4:0];
        best_priority = priority_regs[i];
      end
    end
  end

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
      if (is_valid_priority_reg) read_data <= {28'b0, priority_regs[priority_reg_index[4:0]]};
      else begin
        case (rw_address)
          `RVX_PLIC_PENDING_REG_ADDR:        read_data <= {15'b0, pending_reg, 1'b0};
          `RVX_PLIC_ENABLE_REG_ADDR:         read_data <= {15'b0, enable_reg, 1'b0};
          `RVX_PLIC_THRESHOLD_REG_ADDR:      read_data <= {28'b0, threshold_reg};
          `RVX_PLIC_CLAIM_COMPLETE_REG_ADDR: read_data <= {27'b0, best_id};
          default:                           read_data <= 32'h00000000;
        endcase
      end
    end
  end

  // Register write logic
  // ---------------------------------------------------------------------------

  wire    valid_write_request = write_request && rw_address[1:0] == 2'b00 && write_strobe == 4'b1111;

  integer j;
  always @(posedge clock) begin
    write_response <= reset_n && write_request;
    write_error    <= reset_n && write_request && !valid_write_request;
    if (!reset_n) begin
      for (j = 1; j <= 16; j = j + 1) priority_regs[j] <= 4'd0;
      enable_reg    <= 16'h0000;
      threshold_reg <= 4'd0;
    end
    else if (valid_write_request == 1'b1) begin
      if (is_valid_priority_reg) priority_regs[priority_reg_index[4:0]] <= write_data[3:0];
      else begin
        case (rw_address)
          `RVX_PLIC_ENABLE_REG_ADDR:    enable_reg <= write_data[16:1];
          `RVX_PLIC_THRESHOLD_REG_ADDR: threshold_reg <= write_data[3:0];
          default:                      ;
        endcase
      end
    end
  end

  // Gateway, claim, and completion logic
  // ---------------------------------------------------------------------------

  // Reading the claim/complete register claims the highest-priority pending
  // interrupt (regardless of the threshold) and clears its pending bit.
  wire    claim_request = read_request && is_claim_complete_addr;

  // Writing a source ID to the claim/complete register signals completion to
  // its gateway. IDs of sources that are not enabled are silently ignored.
  wire    complete_request = valid_write_request && is_claim_complete_addr;

  integer k;
  always @(posedge clock) begin
    if (!reset_n) begin
      pending_reg  <= 16'h0000;
      gateway_busy <= 16'h0000;
    end
    else begin
      for (k = 1; k <= 16; k = k + 1) begin
        if (plic_sources[k-1] && !gateway_busy[k]) begin
          pending_reg[k]  <= 1'b1;
          gateway_busy[k] <= 1'b1;
        end
        if (claim_request && best_id == k[4:0]) pending_reg[k] <= 1'b0;
        if (complete_request && write_data == k && enable_reg[k]) gateway_busy[k] <= 1'b0;
      end
    end
  end

  // Interrupt notification logic
  // ---------------------------------------------------------------------------

  always @(posedge clock) begin
    if (!reset_n) begin
      plic_irq <= 1'b0;
    end
    else begin
      plic_irq <= best_priority > threshold_reg;
    end
  end

endmodule
