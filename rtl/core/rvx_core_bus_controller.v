// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

`include "rvx_constants.vh"

module rvx_core_bus_controller #(

    parameter ENABLE_C = 0

) (

    // Global signals
    input wire clock,
    input wire reset_n,

    // Instruction bus interface
    input  wire [31:0] ibus_rdata,
    input  wire        ibus_rresponse,
    output wire [31:0] ibus_address,
    output wire        ibus_rrequest,

    // Data bus interface
    input  wire [31:0] dbus_rdata,
    input  wire        dbus_rresponse,
    input  wire        dbus_wresponse,
    output wire [31:0] dbus_address,
    output wire        dbus_rrequest,
    output wire [31:0] dbus_wdata,
    output wire        dbus_wrequest,
    output wire [ 3:0] dbus_wstrobe,

    // Inputs
    input wire [31:1] program_counter_31_1_s0,
    input wire        flush_pipeline_s1,
    input wire        load_s1,
    input wire        misaligned_load_s1,
    input wire        misaligned_store_s1,
    input wire        store_s1,
    input wire [31:0] store_data_s1,
    input wire [ 3:0] store_strobe_s1,
    input wire        take_trap_s1,
    input wire [31:2] target_address_31_2_s1,
    input wire        execution_stall_s2,

    // Outputs
    output wire        clock_enable,
    output wire [31:0] instruction_s1,
    output wire [31:0] memory_data_s2

);

  // Instruction bus previous state registers
  // ---------------------------------------------------------------------------

  reg [31:0] prev_instruction;  // Instruction held while the pipeline stalls
  reg [31:1] prev_ibus_address;  // PC associated with the current fetch
  reg prev_ibus_rrequest;  // Current fetch, including a reused response

  // Data bus previous state registers
  // ---------------------------------------------------------------------------

  reg [31:0] prev_dbus_address;
  reg [31:0] prev_dbus_wdata;
  reg [3:0] prev_dbus_wstrobe;
  reg prev_dbus_rrequest;
  reg prev_dbus_wrequest;

  // Buffered response registers
  // ---------------------------------------------------------------------------

  reg ibus_rresponse_buf;
  reg [31:0] ibus_rdata_buf;
  reg dbus_rresponse_buf;
  reg [31:0] dbus_rdata_buf;
  reg dbus_wresponse_buf;

  // An early response is retained until all outstanding bus operations complete.
  wire ibus_racknowledge = ibus_rresponse | ibus_rresponse_buf;
  wire dbus_racknowledge = dbus_rresponse | dbus_rresponse_buf;
  wire dbus_wacknowledge = dbus_wresponse | dbus_wresponse_buf;
  wire [31:0] fetched_word = ibus_rresponse_buf ? ibus_rdata_buf : ibus_rdata;
  reg cross_wait;  // Split fetch in progress
  reg [15:0] cross_halfword;  // First half of that instruction

  // A 32-bit instruction in the upper halfword crosses a word boundary. Start
  // another read only after the first response arrives and unless it is flushed.
  wire cross_start = ENABLE_C && !cross_wait && !flush_pipeline_s1 && prev_ibus_rrequest && ibus_racknowledge &&
      prev_ibus_address[1] && fetched_word[17:16] == 2'b11;

  // The next instruction can start in the upper half of the word already
  // returned for the current instruction. Fetch its second half in advance.
  wire prefetch_cross = ENABLE_C && clock_enable && !flush_pipeline_s1 && prev_ibus_rrequest &&
      ibus_racknowledge && program_counter_31_1_s0[1] && fetched_word[17:16] == 2'b11 &&
      program_counter_31_1_s0[31:2] == prev_ibus_address[31:2] + (cross_wait ? 30'd1 : 30'd0);

  // When the next PC is in the second word, retain that response for the next
  // instruction instead of issuing another read for the same word.
  wire reuse_split_word = ENABLE_C && cross_wait && clock_enable && !prefetch_cross &&
      program_counter_31_1_s0[31:2] == prev_ibus_address[31:2] + 30'd1;

  // Clear the first response when starting a split read, so a subsequent
  // acknowledgement and buffered data refer to the second word. Preserve the
  // second response for the next instruction when reuse_split_word is set.
  always @(posedge clock) begin
    if (!reset_n) begin
      ibus_rresponse_buf <= 1'b0;
      ibus_rdata_buf     <= 32'h00000000;
    end
    else if (reuse_split_word) begin
      ibus_rresponse_buf <= 1'b1;
      ibus_rdata_buf     <= fetched_word;
    end
    else if (clock_enable | cross_start) begin
      ibus_rresponse_buf <= 1'b0;
      ibus_rdata_buf     <= 32'h00000000;
    end
    else if (ibus_rresponse & !ibus_rresponse_buf) begin
      ibus_rresponse_buf <= 1'b1;
      ibus_rdata_buf     <= ibus_rdata;
    end
    if (!reset_n | clock_enable) begin
      dbus_rresponse_buf <= 1'b0;
      dbus_rdata_buf     <= 32'h00000000;
      dbus_wresponse_buf <= 1'b0;
    end
    else begin
      if (dbus_rresponse & !dbus_rresponse_buf) begin
        dbus_rresponse_buf <= 1'b1;
        dbus_rdata_buf     <= dbus_rdata;
      end
      if (dbus_wresponse & !dbus_wresponse_buf) begin
        dbus_wresponse_buf <= 1'b1;
      end
    end
  end

  // Global clock enable
  // ---------------------------------------------------------------------------

  // Do not advance on the first half of a split instruction, even if all
  // outstanding responses have arrived. Data responses remain buffered.
  assign clock_enable = !execution_stall_s2 &&
      !((prev_dbus_rrequest & !dbus_racknowledge) | (prev_dbus_wrequest & !dbus_wacknowledge) |
        (prev_ibus_rrequest & !ibus_racknowledge) | cross_start);

  // Instruction bus control
  // ---------------------------------------------------------------------------

  // While stalled on a split fetch, hold the address of the second word.
  assign ibus_address = !reset_n ?
      32'h00000000 : ((cross_start | cross_wait) && !clock_enable ? {prev_ibus_address[31:2], 2'b00} + 32'd4 :
                      (clock_enable ? {program_counter_31_1_s0[31:2], 2'b00} + (prefetch_cross ? 32'd4 : 32'd0) :
                       {prev_ibus_address[31:2], 2'b00}));

  assign ibus_rrequest = !reset_n ?
      1'b0 : (cross_start ? 1'b1 : (clock_enable ? !reuse_split_word : (prev_ibus_rrequest & ~ibus_racknowledge)));

  // Assemble a split instruction, or select the upper halfword for a 16-bit
  // instruction. The decompressor in the core handles the resulting encoding.
  assign instruction_s1 = flush_pipeline_s1 ? `RISCV_NOP_INSTRUCTION :
      (!clock_enable ?
       prev_instruction : (cross_wait ? {fetched_word[15:0], cross_halfword} :
                           (ENABLE_C && prev_ibus_address[1] ? {16'b0, fetched_word[31:16]} : fetched_word)));

  // cross_wait remains set through any data-bus stall after the second response.
  always @(posedge clock) begin
    if (!reset_n) begin
      cross_wait     <= 1'b0;
      cross_halfword <= 16'b0;
    end
    else if (prefetch_cross || cross_start) begin
      cross_wait     <= 1'b1;
      cross_halfword <= fetched_word[31:16];
    end
    else if (clock_enable) begin
      cross_wait     <= 1'b0;
      cross_halfword <= 16'b0;
    end
  end

  always @(posedge clock) begin
    if (!reset_n) begin
      prev_instruction <= `RISCV_NOP_INSTRUCTION;
    end
    else begin
      prev_instruction <= instruction_s1;
    end
  end

  always @(posedge clock) begin
    if (!reset_n) begin
      prev_ibus_address  <= 31'b0;
      prev_ibus_rrequest <= 1'b0;
    end
    else if (clock_enable) begin
      prev_ibus_address  <= program_counter_31_1_s0;
      // A reused word acts as an acknowledged fetch for the next pipeline stage.
      prev_ibus_rrequest <= ibus_rrequest | reuse_split_word;
    end
  end

  // Data bus control
  // ---------------------------------------------------------------------------

  wire store_request = store_s1 & ~misaligned_store_s1 & ~take_trap_s1;

  wire load_request = load_s1 & ~misaligned_load_s1 & ~take_trap_s1 & ~store_s1;

  assign dbus_rrequest = !reset_n ? 1'b0 : (clock_enable ? load_request : (prev_dbus_rrequest & ~dbus_racknowledge));

  assign dbus_address = !reset_n ?
      32'h00000000 : (clock_enable ? {target_address_31_2_s1[31:2], 2'b00} : prev_dbus_address);

  assign dbus_wrequest = !reset_n ? 1'b0 : (clock_enable ? store_request : (prev_dbus_wrequest & ~dbus_wacknowledge));

  assign dbus_wdata = !reset_n ? 32'h00000000 : (clock_enable ? store_data_s1 : prev_dbus_wdata);

  assign dbus_wstrobe = !reset_n ? 4'b0 : (clock_enable ? store_strobe_s1 : prev_dbus_wstrobe);

  assign memory_data_s2 = dbus_rresponse_buf ? dbus_rdata_buf : dbus_rdata;

  always @(posedge clock) begin
    if (!reset_n) begin
      prev_dbus_address  <= 32'h00000000;
      prev_dbus_rrequest <= 1'b0;
      prev_dbus_wdata    <= 32'h00000000;
      prev_dbus_wrequest <= 1'b0;
      prev_dbus_wstrobe  <= 4'b0000;
    end
    else if (clock_enable) begin
      prev_dbus_address  <= dbus_address;
      prev_dbus_rrequest <= dbus_rrequest;
      prev_dbus_wdata    <= dbus_wdata;
      prev_dbus_wrequest <= dbus_wrequest;
      prev_dbus_wstrobe  <= dbus_wstrobe;
    end
  end

endmodule
