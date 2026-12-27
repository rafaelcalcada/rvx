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
    input  wire        ibus_rerror,
    output wire [31:0] ibus_address,
    output wire        ibus_rrequest,

    // Data bus interface
    input  wire [31:0] dbus_rdata,
    input  wire        dbus_rresponse,
    input  wire        dbus_rerror,
    input  wire        dbus_wresponse,
    input  wire        dbus_werror,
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
    output wire        instruction_access_fault_s1,
    output wire [31:0] instruction_fault_address_s1,
    output wire        load_access_fault_s2,
    output wire        store_access_fault_s2,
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
  reg ibus_rerror_buf;
  reg [31:0] ibus_rdata_buf;
  reg dbus_rresponse_buf;
  reg dbus_rerror_buf;
  reg [31:0] dbus_rdata_buf;
  reg dbus_wresponse_buf;
  reg dbus_werror_buf;

  // Split instruction fetch state
  // ---------------------------------------------------------------------------

  reg split_fetch_active;  // A split fetch is in progress
  reg [15:0] split_first_halfword;  // First half of the split instruction

  // Response availability
  // ---------------------------------------------------------------------------

  wire ibus_response_available = ibus_rresponse || ibus_rresponse_buf;
  wire dbus_read_response_available = dbus_rresponse || dbus_rresponse_buf;
  wire dbus_write_response_available = dbus_wresponse || dbus_wresponse_buf;
  wire [31:0] selected_ibus_rdata = ibus_rresponse_buf ? ibus_rdata_buf : ibus_rdata;
  wire selected_ibus_rerror = ibus_rresponse_buf ? ibus_rerror_buf : ibus_rerror;

  // Split instruction detection
  // ---------------------------------------------------------------------------

  wire [31:0] pc_aligned = {program_counter_31_1_s0[31:2], 2'b00};

  wire [31:0] prev_pc_aligned = {prev_ibus_address[31:2], 2'b00};

  wire [31:0] next_word_address = prev_pc_aligned + 32'd4;

  wire upper_halfword_is_32bit = selected_ibus_rdata[17:16] == 2'b11;

  wire fetch_response_usable = prev_ibus_rrequest && ibus_response_available && !selected_ibus_rerror &&
      !flush_pipeline_s1;

  wire current_instruction_crosses_word = prev_ibus_address[1] && upper_halfword_is_32bit;

  wire next_pc_in_fetched_word = pc_aligned == (split_fetch_active ? next_word_address : prev_pc_aligned);

  wire next_instruction_crosses_word = next_pc_in_fetched_word && program_counter_31_1_s0[1] && upper_halfword_is_32bit;

  wire next_pc_in_second_word = pc_aligned == next_word_address;

  // The current instruction starts in the upper halfword; fetch its remaining half.
  wire start_split_fetch = ENABLE_C && !split_fetch_active && fetch_response_usable && current_instruction_crosses_word;

  // The next instruction starts in this word's upper halfword; prefetch its remaining half.
  wire prefetch_split_fetch = ENABLE_C && clock_enable && fetch_response_usable && next_instruction_crosses_word;

  // Reuse the second word if it also contains the next instruction.
  wire reuse_split_fetch_word = ENABLE_C && split_fetch_active && clock_enable && !prefetch_split_fetch &&
      next_pc_in_second_word;

  // Response buffering
  // ---------------------------------------------------------------------------

  always @(posedge clock) begin
    if (!reset_n) begin
      ibus_rresponse_buf <= 1'b0;
      ibus_rerror_buf    <= 1'b0;
      ibus_rdata_buf     <= 32'h00000000;
    end
    else if (reuse_split_fetch_word) begin
      ibus_rresponse_buf <= 1'b1;
      ibus_rerror_buf    <= selected_ibus_rerror;
      ibus_rdata_buf     <= selected_ibus_rdata;
    end
    else if (clock_enable || start_split_fetch) begin
      ibus_rresponse_buf <= 1'b0;
      ibus_rerror_buf    <= 1'b0;
      ibus_rdata_buf     <= 32'h00000000;
    end
    else if (ibus_rresponse && !ibus_rresponse_buf) begin
      ibus_rresponse_buf <= 1'b1;
      ibus_rerror_buf    <= ibus_rerror;
      ibus_rdata_buf     <= ibus_rdata;
    end
    if (!reset_n || clock_enable) begin
      dbus_rresponse_buf <= 1'b0;
      dbus_rerror_buf    <= 1'b0;
      dbus_rdata_buf     <= 32'h00000000;
      dbus_wresponse_buf <= 1'b0;
      dbus_werror_buf    <= 1'b0;
    end
    else begin
      if (dbus_rresponse && !dbus_rresponse_buf) begin
        dbus_rresponse_buf <= 1'b1;
        dbus_rerror_buf    <= dbus_rerror;
        dbus_rdata_buf     <= dbus_rdata;
      end
      if (dbus_wresponse && !dbus_wresponse_buf) begin
        dbus_wresponse_buf <= 1'b1;
        dbus_werror_buf    <= dbus_werror;
      end
    end
  end

  // Global clock enable
  // ---------------------------------------------------------------------------

  wire waiting_for_load_response = prev_dbus_rrequest && !dbus_read_response_available;

  wire waiting_for_store_response = prev_dbus_wrequest && !dbus_write_response_available;

  wire waiting_for_instruction_response = prev_ibus_rrequest && !ibus_response_available;

  assign clock_enable = !execution_stall_s2 && !waiting_for_load_response && !waiting_for_store_response &&
      !waiting_for_instruction_response && !start_split_fetch;

  // Instruction bus control
  // ---------------------------------------------------------------------------

  wire hold_second_word_address = (start_split_fetch || split_fetch_active) && !clock_enable;

  wire start_new_instruction_fetch = clock_enable && !reuse_split_fetch_word;

  assign ibus_address = !reset_n ? 32'h00000000 : hold_second_word_address ? next_word_address :
      clock_enable ? pc_aligned + (prefetch_split_fetch ? 32'd4 : 32'd0) : prev_pc_aligned;

  assign ibus_rrequest = reset_n &&
      (start_split_fetch || start_new_instruction_fetch || (!clock_enable && waiting_for_instruction_response));

  assign instruction_access_fault_s1 = !flush_pipeline_s1 && prev_ibus_rrequest && ibus_response_available &&
      selected_ibus_rerror;

  assign instruction_fault_address_s1 = split_fetch_active ? next_word_address : {prev_ibus_address, 1'b0};

  wire [31:0] assembled_instruction = split_fetch_active ? {selected_ibus_rdata[15:0], split_first_halfword} :
      (ENABLE_C && prev_ibus_address[1]) ? {16'b0, selected_ibus_rdata[31:16]} : selected_ibus_rdata;

  assign instruction_s1 = (flush_pipeline_s1 || instruction_access_fault_s1) ? `RISCV_NOP_INSTRUCTION :
      !clock_enable ? prev_instruction : assembled_instruction;

  always @(posedge clock) begin
    if (!reset_n) begin
      split_fetch_active   <= 1'b0;
      split_first_halfword <= 16'b0;
    end
    else if (prefetch_split_fetch || start_split_fetch) begin
      split_fetch_active   <= 1'b1;
      split_first_halfword <= selected_ibus_rdata[31:16];
    end
    else if (clock_enable) begin
      split_fetch_active   <= 1'b0;
      split_first_halfword <= 16'b0;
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
      prev_ibus_rrequest <= ibus_rrequest || reuse_split_fetch_word;
    end
  end

  // Data bus control
  // ---------------------------------------------------------------------------

  wire store_blocked = misaligned_store_s1 || take_trap_s1;

  wire load_blocked = misaligned_load_s1 || take_trap_s1;

  wire store_request_allowed = store_s1 && !store_blocked;

  wire load_request_allowed = load_s1 && !load_blocked && !store_s1;

  assign dbus_rrequest = !reset_n ?
      1'b0 : (clock_enable ? load_request_allowed : (prev_dbus_rrequest && !dbus_read_response_available));

  assign dbus_address = !reset_n ?
      32'h00000000 : (clock_enable ? {target_address_31_2_s1[31:2], 2'b00} : prev_dbus_address);

  assign dbus_wrequest = !reset_n ?
      1'b0 : (clock_enable ? store_request_allowed : (prev_dbus_wrequest && !dbus_write_response_available));

  assign dbus_wdata = !reset_n ? 32'h00000000 : (clock_enable ? store_data_s1 : prev_dbus_wdata);

  assign dbus_wstrobe = !reset_n ? 4'b0 : (clock_enable ? store_strobe_s1 : prev_dbus_wstrobe);

  assign memory_data_s2 = dbus_rresponse_buf ? dbus_rdata_buf : dbus_rdata;

  wire load_error = dbus_rresponse_buf ? dbus_rerror_buf : dbus_rerror;

  wire store_error = dbus_wresponse_buf ? dbus_werror_buf : dbus_werror;

  assign load_access_fault_s2  = prev_dbus_rrequest && dbus_read_response_available && load_error;

  assign store_access_fault_s2 = prev_dbus_wrequest && dbus_write_response_available && store_error;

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
