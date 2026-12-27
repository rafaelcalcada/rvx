// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

`include "rvx_constants.vh"
`include "rvx_test_macros.vh"

module rvx_core_bus_controller_tb #(

    parameter ENABLE_C = 0

) ();

  // Global signals
  reg            clock;
  reg            reset_n;

  // Instruction bus interface
  reg     [31:0] ibus_rdata;
  reg            ibus_rresponse;
  reg            ibus_rerror;
  wire    [31:0] ibus_address;
  wire           ibus_rrequest;

  // Data bus interface
  reg     [31:0] dbus_rdata;
  reg            dbus_rresponse;
  reg            dbus_rerror;
  reg            dbus_wresponse;
  reg            dbus_werror;
  wire    [31:0] dbus_address;
  wire           dbus_rrequest;
  wire    [31:0] dbus_wdata;
  wire           dbus_wrequest;
  wire    [ 3:0] dbus_wstrobe;

  // Core interface
  reg     [31:1] program_counter_31_1_s0;
  reg            flush_pipeline_s1;
  reg            load_s1;
  reg            misaligned_load_s1;
  reg            misaligned_store_s1;
  reg            store_s1;
  reg     [31:0] store_data_s1;
  reg     [ 3:0] store_strobe_s1;
  reg            take_trap_s1;
  reg     [31:2] target_address_31_2_s1;
  wire           clock_enable;
  wire    [31:0] instruction_s1;
  wire           instruction_access_fault_s1;
  wire    [31:0] instruction_fault_address_s1;
  wire           load_access_fault_s2;
  wire           store_access_fault_s2;
  reg            execution_stall_s2;
  wire    [31:0] memory_data_s2;

  // Test variables
  integer        error_count;

  rvx_core_bus_controller #(

      .ENABLE_C(ENABLE_C)

  ) rvx_core_bus_controller_instance (

      // Global signals
      .clock  (clock),
      .reset_n(reset_n),

      // Instruction bus interface
      .ibus_rdata    (ibus_rdata),
      .ibus_rresponse(ibus_rresponse),
      .ibus_rerror   (ibus_rerror),
      .ibus_address  (ibus_address),
      .ibus_rrequest (ibus_rrequest),

      // Data bus interface
      .dbus_rdata    (dbus_rdata),
      .dbus_rresponse(dbus_rresponse),
      .dbus_rerror   (dbus_rerror),
      .dbus_wresponse(dbus_wresponse),
      .dbus_werror   (dbus_werror),
      .dbus_address  (dbus_address),
      .dbus_rrequest (dbus_rrequest),
      .dbus_wdata    (dbus_wdata),
      .dbus_wrequest (dbus_wrequest),
      .dbus_wstrobe  (dbus_wstrobe),

      // Inputs
      .program_counter_31_1_s0(program_counter_31_1_s0),
      .flush_pipeline_s1      (flush_pipeline_s1),
      .load_s1                (load_s1),
      .misaligned_load_s1     (misaligned_load_s1),
      .misaligned_store_s1    (misaligned_store_s1),
      .store_s1               (store_s1),
      .store_data_s1          (store_data_s1),
      .store_strobe_s1        (store_strobe_s1),
      .take_trap_s1           (take_trap_s1),
      .target_address_31_2_s1 (target_address_31_2_s1),
      .execution_stall_s2     (execution_stall_s2),

      // Outputs
      .clock_enable                (clock_enable),
      .instruction_s1              (instruction_s1),
      .instruction_access_fault_s1 (instruction_access_fault_s1),
      .instruction_fault_address_s1(instruction_fault_address_s1),
      .load_access_fault_s2        (load_access_fault_s2),
      .store_access_fault_s2       (store_access_fault_s2),
      .memory_data_s2              (memory_data_s2)

  );

  localparam CLOCK_PERIOD = 20;
  initial clock = 1'b0;
  always #(CLOCK_PERIOD / 2) clock <= !clock;

  task reset_controller;
    begin
      @(negedge clock);
      reset_n        = 1'b0;
      ibus_rdata     = `RISCV_NOP_INSTRUCTION;
      ibus_rresponse = 1'b0;
      ibus_rerror    = 1'b0;
      dbus_rdata     = 32'h00000000;
      dbus_rresponse = 1'b0;
      dbus_rerror    = 1'b0;
      dbus_wresponse = 1'b0;
      dbus_werror    = 1'b0;
      @(posedge clock);
      #1;
      @(negedge clock);
      reset_n = 1'b1;
    end
  endtask

  task launch_instruction_and_load;
    input [31:0] instruction_address;
    input [31:0] load_address;
    begin
      `RVX_ASSERT(!instruction_address[0], "Instruction address must be halfword-aligned.")
      program_counter_31_1_s0 = instruction_address[31:1];
      target_address_31_2_s1  = load_address[31:2];
      load_s1                 = 1'b1;
      @(posedge clock);
      #1;
      `RVX_ASSERT(ibus_rrequest, "Instruction request was not issued.")
      `RVX_ASSERT(dbus_rrequest, "Data read request was not issued.")
      `RVX_ASSERT(!clock_enable, "Pipeline did not stall for outstanding bus requests.")
      `RVX_ASSERT(ibus_address == {instruction_address[31:2], 2'b00}, "Instruction address was not held.")
      `RVX_ASSERT(dbus_address == load_address, "Data address was not held.")
    end
  endtask

  initial begin

    error_count             = 0;
    flush_pipeline_s1       = 1'b0;
    load_s1                 = 1'b0;
    misaligned_load_s1      = 1'b0;
    misaligned_store_s1     = 1'b0;
    program_counter_31_1_s0 = 31'h00000000;
    store_s1                = 1'b0;
    store_data_s1           = 32'h00000000;
    store_strobe_s1         = 4'b0000;
    take_trap_s1            = 1'b0;
    target_address_31_2_s1  = 30'h00000000;
    execution_stall_s2      = 1'b0;

    $display("");
    $display("Testing instruction response before data response...");
    $display("----------------------------------------------------");

    reset_controller();
    launch_instruction_and_load(32'h00000100, 32'h00000200);

    @(negedge clock);
    ibus_rdata     = 32'h12345678;
    ibus_rresponse = 1'b1;
    @(posedge clock);
    #1;
    @(negedge clock);
    ibus_rresponse = 1'b0;
    `RVX_ASSERT(!ibus_rrequest, "Instruction request was not withdrawn after its response.")
    `RVX_ASSERT(dbus_rrequest, "Data request was not held while awaiting its response.")
    `RVX_ASSERT(!clock_enable, "Pipeline resumed before the data response.")
    `RVX_ASSERT(instruction_s1 == `RISCV_NOP_INSTRUCTION, "Instruction changed while the data request was pending.")

    @(posedge clock);
    #1;
    `RVX_ASSERT(!clock_enable, "A one-cycle instruction response was not retained.")

    @(negedge clock);
    load_s1        = 1'b0;
    dbus_rdata     = 32'h89ABCDEF;
    dbus_rresponse = 1'b1;
    #1;
    `RVX_ASSERT(clock_enable, "Pipeline did not become enabled when both responses arrived.")
    @(posedge clock);
    #1;
    `RVX_ASSERT(!clock_enable, "The next instruction request was not tracked after resume.")
    `RVX_ASSERT(instruction_s1 == 32'h12345678, "Instruction response data was not retained.")
    `RVX_ASSERT(memory_data_s2 == 32'h89ABCDEF, "Data response data was not retained.")
    @(negedge clock);
    dbus_rresponse = 1'b0;

    $display("");
    $display("Testing data response before instruction response...");
    $display("----------------------------------------------------");

    reset_controller();
    launch_instruction_and_load(32'h00000300, 32'h00000400);

    @(negedge clock);
    dbus_rdata     = 32'hCAFEBABE;
    dbus_rresponse = 1'b1;
    @(posedge clock);
    #1;
    `RVX_ASSERT(ibus_rrequest, "Instruction request was not held while awaiting its response.")
    `RVX_ASSERT(!dbus_rrequest, "Data request was not withdrawn after its response.")
    `RVX_ASSERT(!clock_enable, "Pipeline resumed before the instruction response.")
    `RVX_ASSERT(memory_data_s2 == 32'hCAFEBABE, "Early data response was not retained.")

    @(negedge clock);
    dbus_rresponse = 1'b0;
    @(posedge clock);
    #1;
    `RVX_ASSERT(!clock_enable, "A one-cycle data response was not retained.")

    @(negedge clock);
    load_s1        = 1'b0;
    ibus_rdata     = 32'h0BADF00D;
    ibus_rresponse = 1'b1;
    #1;
    `RVX_ASSERT(clock_enable, "Pipeline did not become enabled when both responses arrived.")
    @(posedge clock);
    #1;
    `RVX_ASSERT(instruction_s1 == 32'h0BADF00D, "Instruction response data was not retained.")
    `RVX_ASSERT(memory_data_s2 == 32'hCAFEBABE, "Data response data was lost while waiting for instruction.")
    @(negedge clock);
    ibus_rresponse = 1'b0;
    #1;
    `RVX_ASSERT(!clock_enable, "The next instruction request was not tracked after resume.")

    if (ENABLE_C) begin
      $display("");
      $display("Testing sequential split-fetch prefetch...");
      $display("------------------------------------------");

      reset_controller();
      program_counter_31_1_s0 = 31'h00000080;
      @(posedge clock);
      #1;
      @(negedge clock);
      program_counter_31_1_s0 = 31'h00000081;
      ibus_rdata              = 32'h00930085;
      ibus_rresponse          = 1'b1;
      #1;
      `RVX_ASSERT(clock_enable && instruction_s1 == 32'h00930085, "First compressed instruction was not ready.")
      `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00000104, "Split instruction was not prefetched.")
      @(posedge clock);
      #1;
      @(negedge clock);
      program_counter_31_1_s0 = 31'h00000083;
      ibus_rdata              = 32'h00851234;
      #1;
      `RVX_ASSERT(clock_enable && instruction_s1 == 32'h12340093, "Prefetched split instruction was not ready.")
      `RVX_ASSERT(!ibus_rrequest, "The next instruction word was fetched again.")
      @(posedge clock);
      #1;
      @(negedge clock);
      program_counter_31_1_s0 = 31'h00000084;
      ibus_rresponse          = 1'b0;
      #1;
      `RVX_ASSERT(clock_enable && instruction_s1 == 32'h00000085, "Instruction after prefetch was lost.")

      $display("");
      $display("Testing prefetched split with delayed data response...");
      $display("------------------------------------------------------");

      reset_controller();
      program_counter_31_1_s0 = 31'h00000180;
      @(posedge clock);
      #1;
      @(negedge clock);
      program_counter_31_1_s0 = 31'h00000181;
      ibus_rdata              = 32'h00930085;
      ibus_rresponse          = 1'b1;
      load_s1                 = 1'b1;
      target_address_31_2_s1  = 30'h00000100;
      #1;
      `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00000304 && dbus_rrequest,
                  "Prefetch and load were not issued together.")
      @(posedge clock);
      #1;
      @(negedge clock);
      program_counter_31_1_s0 = 31'h00000183;
      ibus_rdata              = 32'h00851234;
      load_s1                 = 1'b0;
      #1;
      `RVX_ASSERT(!clock_enable && !ibus_rrequest, "Prefetched response was not held during the data stall.")
      @(posedge clock);
      #1;
      @(negedge clock);
      ibus_rresponse = 1'b0;
      dbus_rresponse = 1'b1;
      dbus_rdata     = 32'hcafebabe;
      #1;
      `RVX_ASSERT(clock_enable && instruction_s1 == 32'h12340093, "Prefetched instruction was lost during the stall.")
      `RVX_ASSERT(memory_data_s2 == 32'hcafebabe && !ibus_rrequest, "Data or reused instruction word was lost.")

      $display("");
      $display("Testing prefetch after an execution stall...");
      $display("--------------------------------------------");

      reset_controller();
      load_s1                 = 1'b0;
      program_counter_31_1_s0 = 31'h00000280;
      @(posedge clock);
      #1;
      @(negedge clock);
      program_counter_31_1_s0 = 31'h00000281;
      ibus_rdata              = 32'h00930085;
      ibus_rresponse          = 1'b1;
      execution_stall_s2      = 1'b1;
      #1;
      `RVX_ASSERT(!clock_enable && !ibus_rrequest, "Prefetch started while the pipeline was stalled.")
      @(posedge clock);
      #1;
      @(negedge clock);
      ibus_rresponse     = 1'b0;
      execution_stall_s2 = 1'b0;
      #1;
      `RVX_ASSERT(clock_enable && ibus_rrequest && ibus_address == 32'h00000504,
                  "Buffered instruction did not trigger prefetch on resume.")
      @(posedge clock);
      #1;
      @(negedge clock);
      program_counter_31_1_s0 = 31'h00000283;
      ibus_rdata              = 32'h00851234;
      ibus_rresponse          = 1'b1;
      #1;
      `RVX_ASSERT(clock_enable && instruction_s1 == 32'h12340093, "Prefetch after stall was incorrect.")

      $display("");
      $display("Testing redirect and flush around prefetch...");
      $display("---------------------------------------------");

      reset_controller();
      program_counter_31_1_s0 = 31'h00000380;
      @(posedge clock);
      #1;
      @(negedge clock);
      program_counter_31_1_s0 = 31'h00000480;
      ibus_rdata              = 32'h00930085;
      ibus_rresponse          = 1'b1;
      #1;
      `RVX_ASSERT(clock_enable && ibus_rrequest && ibus_address == 32'h00000900,
                  "Redirect incorrectly prefetched the sequential instruction.")
      program_counter_31_1_s0 = 31'h00000381;
      #1;
      `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00000704, "Split instruction was not prefetched.")
      @(posedge clock);
      #1;
      @(negedge clock);
      flush_pipeline_s1       = 1'b1;
      program_counter_31_1_s0 = 31'h00000480;
      ibus_rdata              = 32'h00851234;
      #1;
      `RVX_ASSERT(clock_enable && instruction_s1 == `RISCV_NOP_INSTRUCTION,
                  "Flushed prefetched instruction was not replaced by a NOP.")
      `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00000900, "Flush did not fetch the redirect target.")
      flush_pipeline_s1 = 1'b0;

      $display("");
      $display("Testing compressed instruction in the upper halfword...");
      $display("------------------------------------------------------");

      reset_controller();
      launch_instruction_and_load(32'h00000102, 32'h00000200);
      @(negedge clock);
      ibus_rdata     = 32'h0085ffff;
      ibus_rresponse = 1'b1;
      #1;
      `RVX_ASSERT(!clock_enable, "Pipeline resumed before the data response.")
      `RVX_ASSERT(!ibus_rrequest, "A compressed instruction must not trigger a second fetch.")
      @(posedge clock);
      #1;
      @(negedge clock);
      ibus_rresponse = 1'b0;
      ibus_rdata     = 32'h00000000;
      dbus_rdata     = 32'hcafebabe;
      dbus_rresponse = 1'b1;
      load_s1        = 1'b0;
      #1;
      `RVX_ASSERT(clock_enable, "Pipeline did not resume after the compressed instruction and load.")
      `RVX_ASSERT(instruction_s1 == 32'h00000085, "Upper compressed halfword was not selected.")
      `RVX_ASSERT(memory_data_s2 == 32'hcafebabe, "Load response was lost.")

      $display("");
      $display("Testing split fetch with early data response...");
      $display("-----------------------------------------------");

      reset_controller();
      launch_instruction_and_load(32'h00000102, 32'h00000200);
      @(negedge clock);
      dbus_rdata     = 32'h12345678;
      dbus_rresponse = 1'b1;
      @(posedge clock);
      #1;
      @(negedge clock);
      dbus_rresponse = 1'b0;
      load_s1        = 1'b0;
      ibus_rdata     = 32'h0093aaaa;
      ibus_rresponse = 1'b1;
      #1;
      `RVX_ASSERT(!clock_enable, "Pipeline did not stall for a split instruction.")
      `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00000104, "Second instruction word was not requested.")
      `RVX_ASSERT(!dbus_rrequest, "Completed load request was reissued.")
      @(posedge clock);
      #1;
      @(negedge clock);
      ibus_rresponse = 1'b0;
      ibus_rdata     = 32'h00000000;
      repeat (2) begin
        @(posedge clock);
        #1;
        `RVX_ASSERT(!clock_enable, "Pipeline resumed before the second instruction word.")
        `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00000104, "Second fetch was not held while waiting.")
        `RVX_ASSERT(memory_data_s2 == 32'h12345678, "Early data response was not retained.")
      end
      @(negedge clock);
      program_counter_31_1_s0 = 31'h00000083;
      ibus_rdata              = 32'h00b31234;
      ibus_rresponse          = 1'b1;
      #1;
      `RVX_ASSERT(clock_enable, "Pipeline did not resume after the second instruction word.")
      `RVX_ASSERT(instruction_s1 == 32'h12340093, "Split instruction was assembled incorrectly.")
      `RVX_ASSERT(memory_data_s2 == 32'h12345678, "Buffered load response was lost.")
      `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00000108, "Next split instruction was not prefetched.")
      @(posedge clock);
      #1;
      @(negedge clock);
      ibus_rresponse = 1'b0;
      #1;
      `RVX_ASSERT(!clock_enable, "The next split instruction did not stall.")
      `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00000108, "Prefetch was not held while waiting.")
      @(posedge clock);
      #1;
      @(negedge clock);
      program_counter_31_1_s0 = 31'h00000085;
      ibus_rdata              = 32'h00855678;
      ibus_rresponse          = 1'b1;
      #1;
      `RVX_ASSERT(clock_enable, "Pipeline did not resume after the next split word.")
      `RVX_ASSERT(instruction_s1 == 32'h567800b3, "Next split instruction was assembled incorrectly.")
      `RVX_ASSERT(!ibus_rrequest, "The next shared word was fetched again.")
      @(posedge clock);
      #1;
      @(negedge clock);
      program_counter_31_1_s0 = 31'h00000086;
      ibus_rresponse          = 1'b0;
      #1;
      `RVX_ASSERT(clock_enable, "Cached compressed instruction was not ready.")
      `RVX_ASSERT(instruction_s1 == 32'h00000085, "Cached compressed instruction was not selected.")
      `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h0000010c, "Fetch after cached instruction was incorrect.")

      $display("");
      $display("Testing split fetch with delayed data response...");
      $display("-------------------------------------------------");

      reset_controller();
      launch_instruction_and_load(32'h00000302, 32'h00000400);
      @(negedge clock);
      ibus_rdata     = 32'h80b3aaaa;
      ibus_rresponse = 1'b1;
      #1;
      `RVX_ASSERT(!clock_enable, "Pipeline did not stall for a split instruction.")
      `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00000304, "Second instruction word was not requested.")
      @(posedge clock);
      #1;
      @(negedge clock);
      ibus_rdata = 32'h00850020;
      #1;
      `RVX_ASSERT(!clock_enable, "Pipeline resumed before the data response.")
      `RVX_ASSERT(!ibus_rrequest, "Second fetch was not withdrawn after its response.")
      @(posedge clock);
      #1;
      @(negedge clock);
      ibus_rresponse = 1'b0;
      ibus_rdata     = 32'h00000000;
      load_s1        = 1'b0;
      repeat (2) begin
        @(posedge clock);
        #1;
        `RVX_ASSERT(!clock_enable, "Pipeline resumed while the data response was delayed.")
        `RVX_ASSERT(!ibus_rrequest, "Completed second fetch was reissued.")
        `RVX_ASSERT(instruction_s1 == `RISCV_NOP_INSTRUCTION, "Instruction changed during the stall.")
      end
      @(negedge clock);
      program_counter_31_1_s0 = 31'h00000183;
      dbus_rdata              = 32'hdeadbeef;
      dbus_rresponse          = 1'b1;
      #1;
      `RVX_ASSERT(clock_enable, "Pipeline did not resume when the data response arrived.")
      `RVX_ASSERT(instruction_s1 == 32'h002080b3, "Buffered split instruction was lost.")
      `RVX_ASSERT(memory_data_s2 == 32'hdeadbeef, "Data response was not accepted.")
      `RVX_ASSERT(!ibus_rrequest, "Buffered split word was fetched again.")
      @(posedge clock);
      #1;
      @(negedge clock);
      program_counter_31_1_s0 = 31'h00000184;
      dbus_rresponse          = 1'b0;
      #1;
      `RVX_ASSERT(clock_enable && instruction_s1 == 32'h00000085, "Buffered next instruction was lost.")
      `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00000308, "Fetch after the buffered word was incorrect.")

      $display("");
      $display("Testing split fetch during an execution stall...");
      reset_controller();
      program_counter_31_1_s0 = 31'h00000281;
      @(posedge clock);
      #1;
      @(negedge clock);
      execution_stall_s2 = 1'b1;
      ibus_rdata         = 32'h0093aaaa;
      ibus_rresponse     = 1'b1;
      #1;
      `RVX_ASSERT(!clock_enable && ibus_rrequest && ibus_address == 32'h00000504,
                  "Split fetch did not start during execution stall.")
      @(posedge clock);
      #1;
      @(negedge clock);
      ibus_rdata = 32'h00851234;
      #1;
      `RVX_ASSERT(!clock_enable && !ibus_rrequest, "Completed split fetch was not held.")
      @(posedge clock);
      #1;
      @(negedge clock);
      ibus_rresponse = 1'b0;
      repeat (3) begin
        @(posedge clock);
        #1;
        `RVX_ASSERT(!clock_enable && !ibus_rrequest, "Split fetch was reissued during execution stall.")
      end
      @(negedge clock);
      program_counter_31_1_s0 = 31'h00000283;
      execution_stall_s2      = 1'b0;
      #1;
      `RVX_ASSERT(clock_enable && instruction_s1 == 32'h12340093, "Stalled split instruction was lost.")
      `RVX_ASSERT(!ibus_rrequest, "Stalled split word was fetched again.")
      @(posedge clock);
      #1;
      @(negedge clock);
      program_counter_31_1_s0 = 31'h00000284;
      #1;
      `RVX_ASSERT(clock_enable && instruction_s1 == 32'h00000085, "Reused compressed instruction was lost.")

      $display("");
      $display("Testing split fetch followed by a redirect...");
      $display("---------------------------------------------");

      reset_controller();
      launch_instruction_and_load(32'h00000702, 32'h00000800);
      @(negedge clock);
      dbus_rresponse = 1'b1;
      ibus_rdata     = 32'h0093aaaa;
      ibus_rresponse = 1'b1;
      #1;
      `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00000704, "Second instruction word was not requested.")
      @(posedge clock);
      #1;
      @(negedge clock);
      dbus_rresponse          = 1'b0;
      load_s1                 = 1'b0;
      program_counter_31_1_s0 = 31'h00000480;
      ibus_rdata              = 32'h00851234;
      #1;
      `RVX_ASSERT(clock_enable && instruction_s1 == 32'h12340093, "Split instruction was not completed.")
      `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00000900, "Redirect incorrectly reused the split word.")

      $display("");
      $display("Testing flush of a crossing instruction...");
      $display("------------------------------------------");

      reset_controller();
      launch_instruction_and_load(32'h00000502, 32'h00000600);
      @(negedge clock);
      flush_pipeline_s1 = 1'b1;
      ibus_rdata        = 32'h0093aaaa;
      ibus_rresponse    = 1'b1;
      #1;
      `RVX_ASSERT(!ibus_rrequest, "A flushed instruction must not trigger a second fetch.")
      `RVX_ASSERT(!clock_enable, "Pipeline resumed before the data response.")
      `RVX_ASSERT(instruction_s1 == `RISCV_NOP_INSTRUCTION, "Flushed instruction was not replaced by a NOP.")
      @(posedge clock);
      #1;
      @(negedge clock);
      ibus_rresponse = 1'b0;
      dbus_rresponse = 1'b1;
      load_s1        = 1'b0;
      #1;
      `RVX_ASSERT(clock_enable, "Pipeline did not resume after the flushed fetch and load.")
      `RVX_ASSERT(instruction_s1 == `RISCV_NOP_INSTRUCTION, "Flushed instruction was not held as a NOP.")
      @(posedge clock);
      #1;
      @(negedge clock);
      flush_pipeline_s1 = 1'b0;
      dbus_rresponse    = 1'b0;
    end
    else begin
      $display("");
      $display("Testing split-fetch bypass with C disabled...");
      $display("----------------------------------------------");

      reset_controller();
      launch_instruction_and_load(32'h00000102, 32'h00000200);
      @(negedge clock);
      ibus_rdata     = 32'h0093aaaa;
      ibus_rresponse = 1'b1;
      #1;
      `RVX_ASSERT(!clock_enable, "Pipeline resumed before the data response.")
      `RVX_ASSERT(!ibus_rrequest, "C-disabled fetch unexpectedly requested a second word.")
      @(posedge clock);
      #1;
      @(negedge clock);
      ibus_rresponse = 1'b0;
      dbus_rresponse = 1'b1;
      load_s1        = 1'b0;
      #1;
      `RVX_ASSERT(clock_enable, "Pipeline did not resume after both responses.")
      `RVX_ASSERT(instruction_s1 == 32'h0093aaaa, "C-disabled fetch did not preserve the full word.")
    end

    $display("");
    $display("Testing load access fault...");
    $display("----------------------------");

    reset_controller();
    launch_instruction_and_load(32'h00000100, 32'h80000000);
    @(negedge clock);
    load_s1        = 1'b0;
    ibus_rdata     = 32'h12345678;
    ibus_rresponse = 1'b1;
    dbus_rdata     = 32'h00000000;
    dbus_rresponse = 1'b1;
    dbus_rerror    = 1'b1;
    #1;
    `RVX_ASSERT(clock_enable && load_access_fault_s2, "Load access fault was not reported.")
    `RVX_ASSERT(!store_access_fault_s2 && !instruction_access_fault_s1, "Unexpected access fault was reported.")
    `RVX_ASSERT(instruction_s1 == 32'h12345678, "Instruction after a faulting load was altered.")
    @(posedge clock);
    #1;
    @(negedge clock);
    ibus_rresponse = 1'b0;
    dbus_rresponse = 1'b0;
    dbus_rerror    = 1'b0;
    #1;
    `RVX_ASSERT(!load_access_fault_s2, "Load access fault persisted after the pipeline advanced.")

    $display("");
    $display("Testing buffered load access fault...");
    $display("-------------------------------------");

    reset_controller();
    launch_instruction_and_load(32'h00000300, 32'h80000004);
    @(negedge clock);
    dbus_rresponse = 1'b1;
    dbus_rerror    = 1'b1;
    @(posedge clock);
    #1;
    @(negedge clock);
    dbus_rresponse = 1'b0;
    dbus_rerror    = 1'b0;
    load_s1        = 1'b0;
    ibus_rdata     = 32'h00000013;
    ibus_rresponse = 1'b1;
    #1;
    `RVX_ASSERT(clock_enable && load_access_fault_s2, "Buffered load access fault was lost.")
    @(posedge clock);
    #1;
    @(negedge clock);
    ibus_rresponse = 1'b0;

    $display("");
    $display("Testing buffered store access fault...");
    $display("--------------------------------------");

    reset_controller();
    program_counter_31_1_s0 = 31'h00000480;
    target_address_31_2_s1  = 30'h20000000;
    store_s1                = 1'b1;
    store_data_s1           = 32'h01234567;
    store_strobe_s1         = 4'b1111;
    @(posedge clock);
    #1;
    `RVX_ASSERT(dbus_wrequest && dbus_address == 32'h80000000, "Store request was not issued.")
    @(negedge clock);
    store_s1       = 1'b0;
    dbus_wresponse = 1'b1;
    dbus_werror    = 1'b1;
    @(posedge clock);
    #1;
    @(negedge clock);
    dbus_wresponse = 1'b0;
    dbus_werror    = 1'b0;
    ibus_rdata     = 32'h00000013;
    ibus_rresponse = 1'b1;
    #1;
    `RVX_ASSERT(clock_enable && store_access_fault_s2, "Buffered store access fault was lost.")
    `RVX_ASSERT(!load_access_fault_s2 && !instruction_access_fault_s1, "Unexpected access fault was reported.")
    @(posedge clock);
    #1;
    @(negedge clock);
    ibus_rresponse = 1'b0;
    #1;
    `RVX_ASSERT(!store_access_fault_s2, "Store access fault persisted after the pipeline advanced.")

    $display("");
    $display("Testing instruction access fault...");
    $display("-----------------------------------");

    reset_controller();
    program_counter_31_1_s0 = 31'h00000040;
    @(posedge clock);
    #1;
    @(negedge clock);
    program_counter_31_1_s0 = 31'h00000042;
    ibus_rdata              = 32'h00000000;
    ibus_rresponse          = 1'b1;
    ibus_rerror             = 1'b1;
    #1;
    `RVX_ASSERT(clock_enable && instruction_access_fault_s1, "Instruction access fault was not reported.")
    `RVX_ASSERT(instruction_fault_address_s1 == 32'h00000080, "Instruction fault address was incorrect.")
    `RVX_ASSERT(instruction_s1 == `RISCV_NOP_INSTRUCTION, "Faulting instruction was not replaced by a NOP.")
    flush_pipeline_s1 = 1'b1;
    #1;
    `RVX_ASSERT(!instruction_access_fault_s1, "Fetch error of a flushed instruction was not discarded.")
    @(posedge clock);
    #1;
    @(negedge clock);
    flush_pipeline_s1 = 1'b0;
    ibus_rresponse    = 1'b0;
    ibus_rerror       = 1'b0;

    $display("");
    $display("Testing buffered instruction access fault...");
    $display("--------------------------------------------");

    reset_controller();
    launch_instruction_and_load(32'h00000200, 32'h00000400);
    @(negedge clock);
    ibus_rdata     = 32'h00000000;
    ibus_rresponse = 1'b1;
    ibus_rerror    = 1'b1;
    @(posedge clock);
    #1;
    @(negedge clock);
    ibus_rresponse = 1'b0;
    ibus_rerror    = 1'b0;
    load_s1        = 1'b0;
    dbus_rresponse = 1'b1;
    #1;
    `RVX_ASSERT(clock_enable && instruction_access_fault_s1, "Buffered instruction access fault was lost.")
    `RVX_ASSERT(instruction_fault_address_s1 == 32'h00000200, "Buffered instruction fault address was incorrect.")
    `RVX_ASSERT(!load_access_fault_s2, "Successful load reported an access fault.")
    @(posedge clock);
    #1;
    @(negedge clock);
    dbus_rresponse = 1'b0;

    $display("");
    $display("Testing unbuffered store access fault...");
    $display("----------------------------------------");

    reset_controller();
    program_counter_31_1_s0 = 31'h00000880;
    target_address_31_2_s1  = 30'h20000010;
    store_s1                = 1'b1;
    store_data_s1           = 32'h89abcdef;
    store_strobe_s1         = 4'b0011;
    @(posedge clock);
    #1;
    `RVX_ASSERT(ibus_rrequest && dbus_wrequest && dbus_address == 32'h80000040, "Store request was not issued.")
    @(negedge clock);
    store_s1                = 1'b0;
    store_strobe_s1         = 4'b0000;
    program_counter_31_1_s0 = 31'h00000882;
    ibus_rdata              = 32'h00108093;
    ibus_rresponse          = 1'b1;
    dbus_wresponse          = 1'b1;
    dbus_werror             = 1'b1;
    #1;
    `RVX_ASSERT(clock_enable && store_access_fault_s2, "Unbuffered store access fault was not reported.")
    `RVX_ASSERT(!load_access_fault_s2 && !instruction_access_fault_s1, "Unexpected access fault was reported.")
    `RVX_ASSERT(instruction_s1 == 32'h00108093, "Instruction after a faulting store was altered.")
    `RVX_ASSERT(!dbus_wrequest && !dbus_rrequest, "Faulting store was reissued.")
    @(posedge clock);
    #1;
    @(negedge clock);
    ibus_rresponse = 1'b0;
    dbus_wresponse = 1'b0;
    dbus_werror    = 1'b0;
    #1;
    `RVX_ASSERT(!store_access_fault_s2, "Store access fault persisted after the pipeline advanced.")

    $display("");
    $display("Testing bus errors without a response...");
    $display("----------------------------------------");

    reset_controller();
    launch_instruction_and_load(32'h00001200, 32'h80000100);
    @(negedge clock);
    load_s1     = 1'b0;
    ibus_rerror = 1'b1;
    dbus_rerror = 1'b1;
    dbus_werror = 1'b1;
    repeat (3) begin
      #1;
      `RVX_ASSERT(!clock_enable, "Pipeline advanced on an error without a response.")
      `RVX_ASSERT(!instruction_access_fault_s1 && !load_access_fault_s2 && !store_access_fault_s2,
                  "An error without a response reported an access fault.")
      `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00001200 && dbus_rrequest && dbus_address == 32'h80000100,
                  "Pending requests were not held.")
      @(posedge clock);
      #1;
      @(negedge clock);
    end
    ibus_rerror    = 1'b0;
    dbus_rerror    = 1'b0;
    dbus_werror    = 1'b0;
    ibus_rdata     = 32'h00208113;
    ibus_rresponse = 1'b1;
    dbus_rdata     = 32'h5a5a5a5a;
    dbus_rresponse = 1'b1;
    #1;
    `RVX_ASSERT(clock_enable && !instruction_access_fault_s1 && !load_access_fault_s2,
                "Successful responses after ignored errors reported an access fault.")
    `RVX_ASSERT(instruction_s1 == 32'h00208113 && memory_data_s2 == 32'h5a5a5a5a, "Response data was lost.")
    @(posedge clock);
    #1;
    @(negedge clock);
    ibus_rresponse = 1'b0;
    dbus_rresponse = 1'b0;

    $display("");
    $display("Testing errors on the inactive data channel...");
    $display("----------------------------------------------");

    reset_controller();
    launch_instruction_and_load(32'h00001280, 32'h80000180);
    @(negedge clock);
    load_s1        = 1'b0;
    ibus_rdata     = 32'h00000013;
    ibus_rresponse = 1'b1;
    dbus_rdata     = 32'h0badf00d;
    dbus_rresponse = 1'b1;
    dbus_wresponse = 1'b1;
    dbus_werror    = 1'b1;
    #1;
    `RVX_ASSERT(clock_enable && !load_access_fault_s2 && !store_access_fault_s2, "A write error was reported for a load.")
    `RVX_ASSERT(memory_data_s2 == 32'h0badf00d, "Load data was lost.")
    @(posedge clock);
    #1;
    @(negedge clock);
    ibus_rresponse = 1'b0;
    dbus_rresponse = 1'b0;
    dbus_wresponse = 1'b0;
    dbus_werror    = 1'b0;

    reset_controller();
    program_counter_31_1_s0 = 31'h000009c0;
    target_address_31_2_s1  = 30'h20000070;
    store_s1                = 1'b1;
    store_data_s1           = 32'h13572468;
    store_strobe_s1         = 4'b1111;
    @(posedge clock);
    #1;
    `RVX_ASSERT(dbus_wrequest && !dbus_rrequest, "Store request was not issued.")
    @(negedge clock);
    store_s1        = 1'b0;
    store_strobe_s1 = 4'b0000;
    ibus_rdata      = 32'h00000013;
    ibus_rresponse  = 1'b1;
    dbus_wresponse  = 1'b1;
    dbus_rresponse  = 1'b1;
    dbus_rerror     = 1'b1;
    #1;
    `RVX_ASSERT(clock_enable && !load_access_fault_s2 && !store_access_fault_s2, "A read error was reported for a store.")
    @(posedge clock);
    #1;
    @(negedge clock);
    ibus_rresponse = 1'b0;
    dbus_wresponse = 1'b0;
    dbus_rresponse = 1'b0;
    dbus_rerror    = 1'b0;

    $display("");
    $display("Testing concurrent instruction and load access faults...");
    $display("--------------------------------------------------------");

    reset_controller();
    launch_instruction_and_load(32'h00001300, 32'h80000200);
    @(negedge clock);
    load_s1                 = 1'b0;
    program_counter_31_1_s0 = 31'h00000982;
    ibus_rdata              = 32'hffffffff;
    ibus_rresponse          = 1'b1;
    ibus_rerror             = 1'b1;
    dbus_rdata              = 32'h00000000;
    dbus_rresponse          = 1'b1;
    dbus_rerror             = 1'b1;
    #1;
    `RVX_ASSERT(clock_enable && instruction_access_fault_s1 && load_access_fault_s2,
                "Concurrent instruction and load access faults were not both reported.")
    `RVX_ASSERT(instruction_fault_address_s1 == 32'h00001300 && !store_access_fault_s2,
                "Concurrent instruction and load fault state was incorrect.")
    `RVX_ASSERT(instruction_s1 == `RISCV_NOP_INSTRUCTION, "Faulting instruction was not replaced by a NOP.")
    @(posedge clock);
    #1;
    @(negedge clock);
    ibus_rresponse = 1'b0;
    ibus_rerror    = 1'b0;
    dbus_rresponse = 1'b0;
    dbus_rerror    = 1'b0;

    $display("");
    $display("Testing concurrent instruction and store access faults...");
    $display("---------------------------------------------------------");

    reset_controller();
    program_counter_31_1_s0 = 31'h00000a00;
    target_address_31_2_s1  = 30'h200000c0;
    store_s1                = 1'b1;
    store_data_s1           = 32'h2468ace0;
    store_strobe_s1         = 4'b1111;
    @(posedge clock);
    #1;
    `RVX_ASSERT(ibus_rrequest && dbus_wrequest, "Fetch and store requests were not issued.")
    @(negedge clock);
    store_s1                = 1'b0;
    store_strobe_s1         = 4'b0000;
    program_counter_31_1_s0 = 31'h00000a02;
    ibus_rdata              = 32'hffffffff;
    ibus_rresponse          = 1'b1;
    ibus_rerror             = 1'b1;
    dbus_wresponse          = 1'b1;
    dbus_werror             = 1'b1;
    #1;
    `RVX_ASSERT(clock_enable && instruction_access_fault_s1 && store_access_fault_s2,
                "Concurrent instruction and store access faults were not both reported.")
    `RVX_ASSERT(instruction_fault_address_s1 == 32'h00001400 && !load_access_fault_s2,
                "Concurrent instruction and store fault state was incorrect.")
    @(posedge clock);
    #1;
    @(negedge clock);
    ibus_rresponse = 1'b0;
    ibus_rerror    = 1'b0;
    dbus_wresponse = 1'b0;
    dbus_werror    = 1'b0;

    $display("");
    $display("Testing instruction access fault during an execution stall...");
    $display("-------------------------------------------------------------");

    reset_controller();
    program_counter_31_1_s0 = 31'h00000a80;
    @(posedge clock);
    #1;
    @(negedge clock);
    program_counter_31_1_s0 = 31'h00000a82;
    execution_stall_s2      = 1'b1;
    ibus_rdata              = 32'hffffffff;
    ibus_rresponse          = 1'b1;
    ibus_rerror             = 1'b1;
    @(posedge clock);
    #1;
    @(negedge clock);
    ibus_rdata     = 32'h00000000;
    ibus_rresponse = 1'b0;
    ibus_rerror    = 1'b0;
    repeat (3) begin
      @(posedge clock);
      #1;
      `RVX_ASSERT(!clock_enable && !ibus_rrequest, "Execution stall did not hold the faulting fetch.")
    end
    @(negedge clock);
    execution_stall_s2 = 1'b0;
    #1;
    `RVX_ASSERT(clock_enable && instruction_access_fault_s1, "Instruction access fault was lost during an execution stall.")
    `RVX_ASSERT(instruction_fault_address_s1 == 32'h00001500, "Instruction fault address changed during an execution stall.")
    `RVX_ASSERT(instruction_s1 == `RISCV_NOP_INSTRUCTION, "Faulting instruction was not replaced by a NOP.")
    @(posedge clock);
    #1;
    @(negedge clock);

    $display("");
    $display("Testing delayed instruction access fault...");
    $display("-------------------------------------------");

    reset_controller();
    program_counter_31_1_s0 = 31'h00000b00;
    @(posedge clock);
    #1;
    @(negedge clock);
    program_counter_31_1_s0 = 31'h00000b02;
    repeat (3) begin
      #1;
      `RVX_ASSERT(!clock_enable && !instruction_access_fault_s1, "Pipeline advanced before the instruction response.")
      `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00001600, "Pending fetch was not held.")
      @(posedge clock);
      #1;
      @(negedge clock);
    end
    ibus_rdata     = 32'h00000000;
    ibus_rresponse = 1'b1;
    ibus_rerror    = 1'b1;
    #1;
    `RVX_ASSERT(clock_enable && instruction_access_fault_s1, "Delayed instruction access fault was not reported.")
    `RVX_ASSERT(instruction_fault_address_s1 == 32'h00001600, "Delayed instruction fault address was incorrect.")
    @(posedge clock);
    #1;
    @(negedge clock);
    ibus_rresponse = 1'b0;
    ibus_rerror    = 1'b0;

    $display("");
    $display("Testing load access fault held across an instruction wait...");
    $display("------------------------------------------------------------");

    reset_controller();
    launch_instruction_and_load(32'h00001680, 32'h80000280);
    @(negedge clock);
    load_s1        = 1'b0;
    dbus_rdata     = 32'hdeadbeef;
    dbus_rresponse = 1'b1;
    dbus_rerror    = 1'b1;
    @(posedge clock);
    #1;
    @(negedge clock);
    dbus_rdata     = 32'h00000000;
    dbus_rresponse = 1'b0;
    dbus_rerror    = 1'b0;
    repeat (3) begin
      @(posedge clock);
      #1;
      `RVX_ASSERT(!clock_enable && ibus_rrequest && !dbus_rrequest,
                  "Faulting load was reissued or the pending fetch was dropped.")
    end
    @(negedge clock);
    ibus_rdata     = 32'h00000013;
    ibus_rresponse = 1'b1;
    #1;
    `RVX_ASSERT(clock_enable && load_access_fault_s2 && !instruction_access_fault_s1,
                "Load access fault was lost during a long instruction wait.")
    @(posedge clock);
    #1;
    @(negedge clock);
    ibus_rresponse = 1'b0;
    #1;
    `RVX_ASSERT(!load_access_fault_s2, "Load access fault persisted after the pipeline advanced.")

    $display("");
    $display("Testing recovery after an instruction access fault...");
    $display("-----------------------------------------------------");

    reset_controller();
    program_counter_31_1_s0 = 31'h00000c00;
    @(posedge clock);
    #1;
    @(negedge clock);
    program_counter_31_1_s0 = 31'h00000c02;
    ibus_rdata              = 32'h00000000;
    ibus_rresponse          = 1'b1;
    ibus_rerror             = 1'b1;
    #1;
    `RVX_ASSERT(clock_enable && instruction_access_fault_s1 && instruction_fault_address_s1 == 32'h00001800,
                "Instruction access fault was not reported.")
    `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00001804, "Sequential fetch was not issued.")
    @(posedge clock);
    #1;
    @(negedge clock);
    // Trap taken: the sequential fetch is still outstanding when the pipeline is flushed.
    flush_pipeline_s1       = 1'b1;
    program_counter_31_1_s0 = 31'h00000080;
    ibus_rresponse          = 1'b0;
    ibus_rerror             = 1'b0;
    #1;
    `RVX_ASSERT(!clock_enable && !instruction_access_fault_s1, "Flushed fetch did not wait for its response.")
    `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00001804, "Outstanding flushed fetch was abandoned.")
    @(posedge clock);
    #1;
    @(negedge clock);
    ibus_rresponse = 1'b1;
    ibus_rerror    = 1'b1;
    #1;
    `RVX_ASSERT(clock_enable && !instruction_access_fault_s1, "Late error of a flushed fetch was reported.")
    `RVX_ASSERT(instruction_s1 == `RISCV_NOP_INSTRUCTION, "Flushed instruction was not replaced by a NOP.")
    `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00000100, "Trap handler fetch was not issued.")
    @(posedge clock);
    #1;
    @(negedge clock);
    flush_pipeline_s1       = 1'b0;
    program_counter_31_1_s0 = 31'h00000082;
    ibus_rdata              = 32'h00108093;
    ibus_rerror             = 1'b0;
    #1;
    `RVX_ASSERT(clock_enable && !instruction_access_fault_s1 && instruction_s1 == 32'h00108093,
                "Trap handler instruction was not delivered.")
    @(posedge clock);
    #1;
    @(negedge clock);
    ibus_rresponse = 1'b0;

    $display("");
    $display("Testing access fault on the trap handler fetch...");
    $display("-------------------------------------------------");

    reset_controller();
    program_counter_31_1_s0 = 31'h00000d00;
    @(posedge clock);
    #1;
    @(negedge clock);
    program_counter_31_1_s0 = 31'h00000d02;
    ibus_rdata              = 32'h00000000;
    ibus_rresponse          = 1'b1;
    ibus_rerror             = 1'b1;
    #1;
    `RVX_ASSERT(instruction_access_fault_s1 && instruction_fault_address_s1 == 32'h00001a00,
                "First instruction access fault was not reported.")
    @(posedge clock);
    #1;
    @(negedge clock);
    flush_pipeline_s1       = 1'b1;
    program_counter_31_1_s0 = 31'h00000080;
    #1;
    `RVX_ASSERT(clock_enable && !instruction_access_fault_s1, "Flushed fetch fault was reported.")
    `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00000100, "Trap handler fetch was not issued.")
    @(posedge clock);
    #1;
    @(negedge clock);
    flush_pipeline_s1       = 1'b0;
    program_counter_31_1_s0 = 31'h00000082;
    #1;
    `RVX_ASSERT(clock_enable && instruction_access_fault_s1, "Trap handler fetch fault was not reported.")
    `RVX_ASSERT(instruction_fault_address_s1 == 32'h00000100, "Trap handler fault address was incorrect.")
    `RVX_ASSERT(instruction_s1 == `RISCV_NOP_INSTRUCTION, "Faulting handler instruction was not replaced by a NOP.")
    @(posedge clock);
    #1;
    @(negedge clock);
    ibus_rresponse = 1'b0;
    ibus_rerror    = 1'b0;

    if (ENABLE_C) begin
      $display("");
      $display("Testing access fault on the second word of a split fetch...");
      $display("-----------------------------------------------------------");

      reset_controller();
      launch_instruction_and_load(32'h00000102, 32'h00000200);
      @(negedge clock);
      dbus_rresponse = 1'b1;
      load_s1        = 1'b0;
      ibus_rdata     = 32'h0093aaaa;
      ibus_rresponse = 1'b1;
      #1;
      `RVX_ASSERT(!clock_enable && ibus_rrequest && ibus_address == 32'h00000104,
                  "Second instruction word was not requested.")
      `RVX_ASSERT(!instruction_access_fault_s1, "First word of a split fetch reported an access fault.")
      @(posedge clock);
      #1;
      @(negedge clock);
      dbus_rresponse          = 1'b0;
      program_counter_31_1_s0 = 31'h00000083;
      ibus_rdata              = 32'h00000000;
      ibus_rerror             = 1'b1;
      #1;
      `RVX_ASSERT(clock_enable && instruction_access_fault_s1, "Second-word access fault was not reported.")
      `RVX_ASSERT(instruction_fault_address_s1 == 32'h00000104, "Second-word fault address was incorrect.")
      `RVX_ASSERT(instruction_s1 == `RISCV_NOP_INSTRUCTION, "Faulting split instruction was not replaced by a NOP.")
      @(posedge clock);
      #1;
      @(negedge clock);
      ibus_rresponse = 1'b0;
      ibus_rerror    = 1'b0;

      $display("");
      $display("Testing access fault on the first word of a split fetch...");
      $display("----------------------------------------------------------");

      reset_controller();
      launch_instruction_and_load(32'h00000302, 32'h00000400);
      @(negedge clock);
      dbus_rresponse = 1'b1;
      load_s1        = 1'b0;
      ibus_rdata     = 32'hffffffff;
      ibus_rresponse = 1'b1;
      ibus_rerror    = 1'b1;
      #1;
      `RVX_ASSERT(clock_enable, "A failed first word started a split fetch.")
      `RVX_ASSERT(ibus_address == 32'h00000300, "A failed first word triggered a prefetch.")
      `RVX_ASSERT(instruction_access_fault_s1 && instruction_fault_address_s1 == 32'h00000302,
                  "First-word access fault was not reported correctly.")
      @(posedge clock);
      #1;
      @(negedge clock);
      dbus_rresponse = 1'b0;
      ibus_rresponse = 1'b0;
      ibus_rerror    = 1'b0;

      $display("");
      $display("Testing access fault on a prefetched split word...");
      $display("--------------------------------------------------");

      reset_controller();
      program_counter_31_1_s0 = 31'h00000580;
      @(posedge clock);
      #1;
      @(negedge clock);
      program_counter_31_1_s0 = 31'h00000581;
      ibus_rdata              = 32'h00930085;
      ibus_rresponse          = 1'b1;
      #1;
      `RVX_ASSERT(clock_enable && ibus_rrequest && ibus_address == 32'h00000b04, "Split word was not prefetched.")
      @(posedge clock);
      #1;
      @(negedge clock);
      program_counter_31_1_s0 = 31'h00000583;
      ibus_rdata              = 32'h00000000;
      ibus_rerror             = 1'b1;
      #1;
      `RVX_ASSERT(clock_enable && instruction_access_fault_s1, "Prefetched word access fault was not reported.")
      `RVX_ASSERT(instruction_fault_address_s1 == 32'h00000b04, "Prefetched word fault address was incorrect.")
      @(posedge clock);
      #1;
      @(negedge clock);
      ibus_rresponse = 1'b0;
      ibus_rerror    = 1'b0;

      $display("");
      $display("Testing flushed prefetch with an access fault...");
      $display("------------------------------------------------");

      reset_controller();
      program_counter_31_1_s0 = 31'h00000680;
      @(posedge clock);
      #1;
      @(negedge clock);
      program_counter_31_1_s0 = 31'h00000681;
      ibus_rdata              = 32'h00930085;
      ibus_rresponse          = 1'b1;
      #1;
      `RVX_ASSERT(clock_enable && ibus_rrequest && ibus_address == 32'h00000d04, "Split word was not prefetched.")
      @(posedge clock);
      #1;
      @(negedge clock);
      flush_pipeline_s1       = 1'b1;
      program_counter_31_1_s0 = 31'h00000780;
      ibus_rdata              = 32'h00000000;
      ibus_rerror             = 1'b1;
      #1;
      `RVX_ASSERT(clock_enable && !instruction_access_fault_s1, "Flushed prefetch access fault was not discarded.")
      `RVX_ASSERT(instruction_s1 == `RISCV_NOP_INSTRUCTION, "Flushed instruction was not replaced by a NOP.")
      `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00000f00, "Faulting prefetch blocked the redirect.")
      @(posedge clock);
      #1;
      @(negedge clock);
      flush_pipeline_s1       = 1'b0;
      program_counter_31_1_s0 = 31'h00000782;
      ibus_rdata              = 32'h00108093; // addi x1, x1, 1
      ibus_rerror             = 1'b0;
      #1;
      `RVX_ASSERT(clock_enable && !instruction_access_fault_s1 && instruction_s1 == 32'h00108093,
                  "Faulting prefetch corrupted the instruction at the redirect target.")
      @(posedge clock);
      #1;
      @(negedge clock);
      ibus_rresponse    = 1'b0;

      $display("");
      $display("Testing recovery after a fault on a reused split word...");
      $display("--------------------------------------------------------");

      reset_controller();
      program_counter_31_1_s0 = 31'h00000880;
      @(posedge clock);
      #1;
      @(negedge clock);
      program_counter_31_1_s0 = 31'h00000881;
      ibus_rdata              = 32'h00930085;
      ibus_rresponse          = 1'b1;
      #1;
      `RVX_ASSERT(clock_enable && ibus_rrequest && ibus_address == 32'h00001104, "Split word was not prefetched.")
      @(posedge clock);
      #1;
      @(negedge clock);
      // The next sequential PC lies in the faulting word, so the response is reused.
      program_counter_31_1_s0 = 31'h00000883;
      ibus_rdata              = 32'h00000000;
      ibus_rerror             = 1'b1;
      #1;
      `RVX_ASSERT(clock_enable && instruction_access_fault_s1 && instruction_fault_address_s1 == 32'h00001104,
                  "Prefetched word access fault was not reported.")
      `RVX_ASSERT(!ibus_rrequest, "The faulting split word was not reused.")
      @(posedge clock);
      #1;
      @(negedge clock);
      flush_pipeline_s1       = 1'b1;
      program_counter_31_1_s0 = 31'h00000080;
      ibus_rresponse          = 1'b0;
      ibus_rerror             = 1'b0;
      #1;
      `RVX_ASSERT(clock_enable && !instruction_access_fault_s1, "Reused faulting word was not discarded.")
      `RVX_ASSERT(instruction_s1 == `RISCV_NOP_INSTRUCTION, "Flushed instruction was not replaced by a NOP.")
      `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00000100, "Reused faulting word blocked the trap handler fetch.")
      @(posedge clock);
      #1;
      @(negedge clock);
      flush_pipeline_s1       = 1'b0;
      program_counter_31_1_s0 = 31'h00000082;
      ibus_rdata              = 32'h00108093;
      ibus_rresponse          = 1'b1;
      #1;
      `RVX_ASSERT(clock_enable && !instruction_access_fault_s1 && instruction_s1 == 32'h00108093,
                  "Reused faulting word corrupted the trap handler instruction.")
      @(posedge clock);
      #1;
      @(negedge clock);
      ibus_rresponse = 1'b0;

      $display("");
      $display("Testing access fault on an upper compressed halfword...");
      $display("-------------------------------------------------------");

      reset_controller();
      program_counter_31_1_s0 = 31'h00000900;
      @(posedge clock);
      #1;
      @(negedge clock);
      program_counter_31_1_s0 = 31'h00000901;
      ibus_rdata              = 32'h00850085;
      ibus_rresponse          = 1'b1;
      #1;
      `RVX_ASSERT(clock_enable && !instruction_access_fault_s1 && instruction_s1 == 32'h00850085,
                  "Lower compressed halfword was not delivered.")
      `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00001200, "Upper compressed halfword was not fetched.")
      @(posedge clock);
      #1;
      @(negedge clock);
      program_counter_31_1_s0 = 31'h00000903;
      ibus_rdata              = 32'hffffffff;
      ibus_rerror             = 1'b1;
      #1;
      `RVX_ASSERT(clock_enable, "A failed upper halfword started a split fetch.")
      `RVX_ASSERT(instruction_access_fault_s1 && instruction_fault_address_s1 == 32'h00001202,
                  "Upper halfword access fault was not reported correctly.")
      `RVX_ASSERT(instruction_s1 == `RISCV_NOP_INSTRUCTION, "Faulting halfword was not replaced by a NOP.")
      `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00001204, "A failed upper halfword triggered a prefetch.")
      @(posedge clock);
      #1;
      @(negedge clock);
      ibus_rresponse = 1'b0;
      ibus_rerror    = 1'b0;

      $display("");
      $display("Testing recovery after a fault on a split second word...");
      $display("--------------------------------------------------------");

      reset_controller();
      launch_instruction_and_load(32'h00001302, 32'h00000200);
      @(negedge clock);
      dbus_rresponse = 1'b1;
      load_s1        = 1'b0;
      ibus_rdata     = 32'h0093aaaa;
      ibus_rresponse = 1'b1;
      #1;
      `RVX_ASSERT(!clock_enable && ibus_rrequest && ibus_address == 32'h00001304,
                  "Second instruction word was not requested.")
      @(posedge clock);
      #1;
      @(negedge clock);
      // The next PC is outside the second word, so a new fetch is issued instead of reusing it.
      dbus_rresponse          = 1'b0;
      program_counter_31_1_s0 = 31'h00000a00;
      ibus_rdata              = 32'h00000000;
      ibus_rerror             = 1'b1;
      #1;
      `RVX_ASSERT(clock_enable && instruction_access_fault_s1 && instruction_fault_address_s1 == 32'h00001304,
                  "Second-word access fault was not reported.")
      `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00001400, "Fetch after a split fault was incorrect.")
      @(posedge clock);
      #1;
      @(negedge clock);
      flush_pipeline_s1       = 1'b1;
      program_counter_31_1_s0 = 31'h00000080;
      ibus_rresponse          = 1'b0;
      ibus_rerror             = 1'b0;
      repeat (2) begin
        #1;
        `RVX_ASSERT(!clock_enable && !instruction_access_fault_s1, "Flushed fetch did not wait for its response.")
        `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00001400, "Pending fetch address changed after a split fault.")
        @(posedge clock);
        #1;
        @(negedge clock);
      end
      ibus_rdata     = 32'h12345678;
      ibus_rresponse = 1'b1;
      #1;
      `RVX_ASSERT(clock_enable && !instruction_access_fault_s1, "Flushed instruction reported an access fault.")
      `RVX_ASSERT(instruction_s1 == `RISCV_NOP_INSTRUCTION, "Flushed instruction was not replaced by a NOP.")
      `RVX_ASSERT(ibus_rrequest && ibus_address == 32'h00000100, "Trap handler fetch was not issued.")
      @(posedge clock);
      #1;
      @(negedge clock);
      flush_pipeline_s1       = 1'b0;
      program_counter_31_1_s0 = 31'h00000082;
      ibus_rdata              = 32'h00108093;
      #1;
      `RVX_ASSERT(clock_enable && !instruction_access_fault_s1 && instruction_s1 == 32'h00108093,
                  "Failed split fetch corrupted the trap handler instruction.")
      @(posedge clock);
      #1;
      @(negedge clock);
      ibus_rresponse = 1'b0;
    end

    $display("");
    $display("Testing write response before instruction response...");
    $display("---------------------------------------------------");

    reset_controller();
    program_counter_31_1_s0 = 31'h00000280;
    target_address_31_2_s1  = 30'h00000180;
    store_s1                = 1'b1;
    store_data_s1           = 32'hA5A55A5A;
    store_strobe_s1         = 4'b0101;
    @(posedge clock);
    #1;
    `RVX_ASSERT(ibus_rrequest, "Instruction request was not issued for the store.")
    `RVX_ASSERT(dbus_wrequest, "Data write request was not issued.")
    `RVX_ASSERT(!clock_enable, "Pipeline did not stall for the outstanding write.")
    `RVX_ASSERT(dbus_address == 32'h00000600, "Data write address was incorrect.")
    `RVX_ASSERT(dbus_wdata == 32'hA5A55A5A, "Data write payload was incorrect.")
    `RVX_ASSERT(dbus_wstrobe == 4'b0101, "Data write strobe was incorrect.")

    @(negedge clock);
    dbus_wresponse = 1'b1;
    @(posedge clock);
    #1;
    `RVX_ASSERT(!clock_enable, "Pipeline resumed before the instruction response.")
    `RVX_ASSERT(ibus_rrequest, "Instruction request was not held while awaiting its response.")
    `RVX_ASSERT(!dbus_wrequest, "Completed write request was not withdrawn.")
    `RVX_ASSERT(dbus_wdata == 32'hA5A55A5A, "Write payload changed while the pipeline was stalled.")
    `RVX_ASSERT(dbus_wstrobe == 4'b0101, "Write strobe changed while the pipeline was stalled.")

    @(negedge clock);
    dbus_wresponse = 1'b0;
    store_s1       = 1'b0;
    @(posedge clock);
    #1;
    `RVX_ASSERT(!clock_enable, "One-cycle write response was not retained while stalled.")
    `RVX_ASSERT(!dbus_wrequest, "Completed write request was reissued while stalled.")

    @(negedge clock);
    ibus_rdata     = 32'h55AA55AA;
    ibus_rresponse = 1'b1;
    #1;
    `RVX_ASSERT(clock_enable, "Pipeline did not resume after both responses arrived.")
    @(posedge clock);
    #1;
    `RVX_ASSERT(instruction_s1 == 32'h55AA55AA, "Instruction response data was not accepted.")
    `RVX_ASSERT(!dbus_wrequest, "Completed write request was reissued after resume.")
    @(negedge clock);
    ibus_rresponse = 1'b0;
    #1;
    `RVX_ASSERT(!clock_enable, "The next instruction request was not tracked after resume.")

    $display("");
    $display("Testing instruction response before write response...");
    $display("---------------------------------------------------");

    reset_controller();
    program_counter_31_1_s0 = 31'h00000380;
    target_address_31_2_s1  = 30'h00000200;
    store_s1                = 1'b1;
    store_data_s1           = 32'hDEADBEEF;
    store_strobe_s1         = 4'b1010;
    @(posedge clock);
    #1;
    `RVX_ASSERT(ibus_rrequest, "Instruction request was not issued for the store.")
    `RVX_ASSERT(dbus_wrequest, "Data write request was not issued.")
    `RVX_ASSERT(!dbus_rrequest, "Store unexpectedly issued a data read request.")
    `RVX_ASSERT(!clock_enable, "Pipeline did not stall for the outstanding write.")
    `RVX_ASSERT(dbus_address == 32'h00000800, "Data write address was incorrect.")
    `RVX_ASSERT(dbus_wdata == 32'hDEADBEEF, "Data write payload was incorrect.")
    `RVX_ASSERT(dbus_wstrobe == 4'b1010, "Data write strobe was incorrect.")

    @(negedge clock);
    ibus_rdata     = 32'h11223344;
    ibus_rresponse = 1'b1;
    @(posedge clock);
    #1;
    `RVX_ASSERT(!ibus_rrequest, "Completed instruction request was not withdrawn.")
    `RVX_ASSERT(!clock_enable, "Pipeline resumed before the write response.")
    `RVX_ASSERT(instruction_s1 == `RISCV_NOP_INSTRUCTION, "Instruction changed while the write request was pending.")

    @(negedge clock);
    ibus_rresponse          = 1'b0;
    ibus_rdata              = 32'h00000000;
    program_counter_31_1_s0 = 31'h00000480;
    target_address_31_2_s1  = 30'h00000280;
    store_s1                = 1'b0;
    store_data_s1           = 32'h00000000;
    store_strobe_s1         = 4'b0000;
    repeat (3) begin
      @(posedge clock);
      #1;
      `RVX_ASSERT(!clock_enable, "Pipeline resumed while the write response was delayed.")
      `RVX_ASSERT(!ibus_rrequest, "Completed instruction request was reissued while stalled.")
      `RVX_ASSERT(ibus_address == 32'h00000700, "Instruction address changed while stalled.")
      `RVX_ASSERT(dbus_wrequest, "Write request was withdrawn before its response.")
      `RVX_ASSERT(dbus_address == 32'h00000800, "Pending write address changed while stalled.")
      `RVX_ASSERT(dbus_wdata == 32'hDEADBEEF, "Pending write payload changed while stalled.")
      `RVX_ASSERT(dbus_wstrobe == 4'b1010, "Pending write strobe changed while stalled.")
      `RVX_ASSERT(instruction_s1 == `RISCV_NOP_INSTRUCTION, "Instruction changed while the write response was delayed.")
    end

    @(negedge clock);
    dbus_wresponse = 1'b1;
    #1;
    `RVX_ASSERT(clock_enable, "Pipeline did not resume when the delayed write response arrived.")
    `RVX_ASSERT(!dbus_wrequest, "Completed write request was not withdrawn.")
    `RVX_ASSERT(instruction_s1 == 32'h11223344, "Buffered instruction was lost during the write stall.")
    @(posedge clock);
    #1;
    `RVX_ASSERT(instruction_s1 == 32'h11223344, "Buffered instruction was not retained after resume.")
    `RVX_ASSERT(ibus_rrequest, "The next instruction request was not issued after resume.")
    `RVX_ASSERT(ibus_address == 32'h00000900, "The next instruction address was not accepted.")
    `RVX_ASSERT(!dbus_wrequest, "Completed write request was reissued after resume.")
    @(negedge clock);
    dbus_wresponse = 1'b0;
    #1;
    `RVX_ASSERT(!clock_enable, "The next instruction request was not tracked after resume.")

    $display("");
    $display("Testing execution stall with an early instruction response...");
    reset_controller();
    program_counter_31_1_s0 = 31'h00000500;
    @(posedge clock);
    #1;
    @(negedge clock);
    execution_stall_s2 = 1'b1;
    ibus_rdata         = 32'h1234abcd;
    ibus_rresponse     = 1'b1;
    @(posedge clock);
    #1;
    @(negedge clock);
    ibus_rresponse = 1'b0;
    repeat (3) begin
      @(posedge clock);
      #1;
      `RVX_ASSERT(!clock_enable, "Execution stall did not hold the pipeline.")
      `RVX_ASSERT(!ibus_rrequest, "Completed instruction request was reissued during execution stall.")
    end
    @(negedge clock);
    execution_stall_s2 = 1'b0;
    #1;
    `RVX_ASSERT(clock_enable, "Pipeline did not resume after execution stall.")
    `RVX_ASSERT(instruction_s1 == 32'h1234abcd, "Instruction response was lost during execution stall.")

    $display("");
    $display("Testbench result:");
    $display("-----------------");
    $display("");
    if (error_count === 0) $display("Passed RTL testbench for the RVX core bus controller.");
    else $display("[ERROR] RVX core bus controller failed one or more unit tests.");
    $display("");

    $finish();

  end

endmodule
