// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

`include "rvx_constants.vh"

module rvx_core #(

    parameter ENABLE_E     = 0,
    parameter ENABLE_C     = 0,
    parameter ENABLE_M     = 0,
    parameter ENABLE_ZMMUL = 0

) (

    // Global signals
    input wire clock,
    input wire reset_n,

    // Instruction bus
    input  wire [31:0] ibus_rdata,
    input  wire        ibus_rresponse,
    input  wire        ibus_rerror,
    output wire [31:0] ibus_address,
    output wire        ibus_rrequest,

    // Data bus
    input  wire [31:0] dbus_rdata,
    input  wire        dbus_rresponse,
    input  wire        dbus_rerror,
    input  wire        dbus_wresponse,
    input  wire        dbus_werror,
    output wire [31:0] dbus_address,
    output wire        dbus_rrequest,
    output wire [31:0] dbus_wdata,
    output wire [ 3:0] dbus_wstrobe,
    output wire        dbus_wrequest,

    // Interrupt signals
    input wire irq_external,
    input wire irq_software,
    input wire irq_timer,

    // Memory-mapped timer
    input wire [63:0] timer

);

  // Register file parameters
  // ---------------------------------------------------------------------------

  localparam INTEGER_FILE_ADDRESS_LENGTH = ENABLE_E ? 4 : 5;

  // Global signals
  // ---------------------------------------------------------------------------

  wire        clock_enable;

  // Pipeline stage 1 signals
  // ---------------------------------------------------------------------------

  wire [31:0] program_counter_s0;  // Program counter at stage 0

  // Pipeline stage 1 signals
  // ---------------------------------------------------------------------------

  wire        alu_2nd_operand_sel_s1;
  wire [ 3:0] alu_operation_code_s1;
  wire        branch_s1;
  wire [ 3:0] core_state_s1;
  wire [11:0] csr_address_s1;
  wire [ 2:0] csr_operation_s1;
  wire [ 2:0] counter_enable_s1;
  wire        csr_write_request_s1;
  wire        ebreak_s1;
  wire        ecall_s1;
  wire [31:0] exception_address_s1;
  wire        flush_pipeline_s1;
  wire        global_interrupt_enable_s1;
  wire        illegal_instruction_s1;
  wire [31:0] immediate_s1;
  wire [ 2:0] immediate_type_s1;
  wire        instruction_access_fault_s1;
  wire [31:0] instruction_fault_address_s1;
  wire        integer_file_write_request_s1;
  wire        interrupt_pending_s1;
  wire [31:0] instruction_s1;
  wire [31:0] raw_instruction_s1;
  wire        compressed_s1;
  wire [ 2:0] funct3_s1;
  wire        jump_s1;
  wire        load_s1;
  wire [ 1:0] load_size_s1;
  wire        load_unsigned_s1;
  wire        machine_mode_s1;
  wire        misaligned_instruction_address_s1;
  wire        misaligned_load_s1;
  wire        misaligned_store_s1;
  wire        mret_s1;
  wire [31:0] next_program_counter_s1;
  reg  [31:0] program_counter_s1;
  wire [INTEGER_FILE_ADDRESS_LENGTH-1:0] rd_address_s1;
  wire [INTEGER_FILE_ADDRESS_LENGTH-1:0] rs1_address_s1;
  wire [31:0] rs1_data_s1;
  wire [INTEGER_FILE_ADDRESS_LENGTH-1:0] rs2_address_s1;
  wire [31:0] rs2_data_s1;
  wire        store_s1;
  wire [31:0] store_data_s1;
  wire [ 3:0] store_strobe_s1;
  wire        take_branch_s1;
  wire        take_trap_s1;
  wire [31:0] target_address_s1;
  wire        target_address_sel_s1;
  wire [31:0] trap_handler_address_s1;
  wire [ 2:0] writeback_mux_sel_s1;

  // Pipeline stage 2 signals
  // ---------------------------------------------------------------------------

  reg         alu_2nd_operand_sel_s2;
  reg  [ 3:0] alu_operation_code_s2;
  wire [31:0] alu_output_s2;
  reg  [11:0] csr_address_s2;
  wire [31:0] csr_data_out_s2;
  reg  [ 2:0] csr_operation_s2;
  reg         csr_write_request_s2;
  wire        execution_stall_s2;
  reg  [31:0] immediate_s2;
  reg         integer_file_write_request_s2;
  wire [31:0] load_data_s2;
  wire        load_access_fault_s2;
  reg  [ 1:0] load_size_s2;
  reg         load_unsigned_s2;
  wire [31:0] memory_data_s2;
  wire [31:0] multiply_divide_output_s2;
  reg  [31:0] program_counter_s2;
  reg  [31:0] return_address_s2;
  reg  [INTEGER_FILE_ADDRESS_LENGTH-1:0] rd_address_s2;
  reg  [31:0] rs1_data_s2;
  reg  [31:0] rs2_data_s2;
  wire        store_access_fault_s2;
  reg  [31:0] target_address_s2;
  reg  [ 2:0] writeback_mux_sel_s2;
  reg  [31:0] writeback_output_s2;

  // Bus controller
  // ---------------------------------------------------------------------------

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
      .program_counter_31_1_s0(program_counter_s0[31:1]),
      .flush_pipeline_s1      (flush_pipeline_s1),
      .load_s1                (load_s1),
      .misaligned_load_s1     (misaligned_load_s1),
      .misaligned_store_s1    (misaligned_store_s1),
      .store_s1               (store_s1),
      .store_data_s1          (store_data_s1),
      .store_strobe_s1        (store_strobe_s1),
      .take_trap_s1           (take_trap_s1),
      .target_address_31_2_s1 (target_address_s1[31:2]),
      .execution_stall_s2     (execution_stall_s2),

      // Outputs
      .clock_enable                (clock_enable),
      .instruction_s1              (raw_instruction_s1),
      .instruction_access_fault_s1 (instruction_access_fault_s1),
      .instruction_fault_address_s1(instruction_fault_address_s1),
      .load_access_fault_s2        (load_access_fault_s2),
      .store_access_fault_s2       (store_access_fault_s2),
      .memory_data_s2              (memory_data_s2)

  );

  // Pipeline stage 0 - instruction fetch
  // ---------------------------------------------------------------------------

  rvx_core_pc_gen rvx_core_pc_gen_instance (

      // Inputs
      .core_state_s1          (core_state_s1),
      .exception_address_s1   (exception_address_s1),
      .next_program_counter_s1(next_program_counter_s1),
      .trap_handler_address_s1(trap_handler_address_s1),

      // Outputs
      .program_counter_s0(program_counter_s0)

  );

  always @(posedge clock) begin : pipeline_s0_to_s1_registers
    if (!reset_n) begin
      program_counter_s1 <= 32'h00000000;
    end
    else if (clock_enable) begin
      program_counter_s1 <= program_counter_s0;
    end
  end

  // Pipeline stage 1 - decode, branch and jump
  // ---------------------------------------------------------------------------

  generate
    if (ENABLE_C) begin : gen_decompressor
      assign compressed_s1 = raw_instruction_s1[1:0] != 2'b11;
      rvx_core_decompressor rvx_core_decompressor_instance (
          .instruction (raw_instruction_s1),
          .decompressed(instruction_s1)
      );
    end
    else begin : gen_no_decompressor
      assign compressed_s1  = 1'b0;
      assign instruction_s1 = raw_instruction_s1;
    end
  endgenerate

  assign csr_address_s1 = instruction_s1[31:20];
  assign funct3_s1      = instruction_s1[14:12];
  assign rd_address_s1  = instruction_s1[INTEGER_FILE_ADDRESS_LENGTH-1+7:7];
  assign rs1_address_s1 = instruction_s1[INTEGER_FILE_ADDRESS_LENGTH-1+15:15];
  assign rs2_address_s1 = instruction_s1[INTEGER_FILE_ADDRESS_LENGTH-1+20:20];

  rvx_core_address_gen #(
      .ENABLE_C(ENABLE_C)
  ) rvx_core_address_gen_instance (

      // Inputs
      .immediate_s1         (immediate_s1),
      .funct3_1_0_s1        (funct3_s1[1:0]),
      .compressed_s1        (compressed_s1),
      .load_s1              (load_s1),
      .program_counter_s1   (program_counter_s1),
      .rs1_data_s1          (rs1_data_s1),
      .store_s1             (store_s1),
      .take_branch_s1       (take_branch_s1),
      .target_address_sel_s1(target_address_sel_s1),

      // Outputs
      .misaligned_instruction_address_s1(misaligned_instruction_address_s1),
      .misaligned_load_s1               (misaligned_load_s1),
      .misaligned_store_s1              (misaligned_store_s1),
      .target_address_s1                (target_address_s1),
      .next_program_counter_s1          (next_program_counter_s1)

  );

  rvx_core_immediate_gen rvx_core_immediate_gen_instance (

      // Inputs
      .instruction_31_7_s1(instruction_s1[31:7]),
      .immediate_type_s1  (immediate_type_s1),

      // Outputs
      .immediate_s1(immediate_s1)

  );

  rvx_core_decoder #(

      .ENABLE_E    (ENABLE_E),
      .ENABLE_M    (ENABLE_M),
      .ENABLE_ZMMUL(ENABLE_ZMMUL)

  ) rvx_core_decoder_instance (

      // Inputs
      .instruction_s1   (instruction_s1),
      .machine_mode_s1  (machine_mode_s1),
      .counter_enable_s1(counter_enable_s1),

      // Outputs
      .alu_operation_code_s1        (alu_operation_code_s1),
      .alu_2nd_operand_sel_s1       (alu_2nd_operand_sel_s1),
      .branch_s1                    (branch_s1),
      .csr_operation_s1             (csr_operation_s1),
      .csr_write_request_s1         (csr_write_request_s1),
      .ebreak_s1                    (ebreak_s1),
      .ecall_s1                     (ecall_s1),
      .immediate_type_s1            (immediate_type_s1),
      .illegal_instruction_s1       (illegal_instruction_s1),
      .integer_file_write_request_s1(integer_file_write_request_s1),
      .jump_s1                      (jump_s1),
      .load_size_s1                 (load_size_s1),
      .load_s1                      (load_s1),
      .load_unsigned_s1             (load_unsigned_s1),
      .mret_s1                      (mret_s1),
      .store_s1                     (store_s1),
      .target_address_sel_s1        (target_address_sel_s1),
      .writeback_mux_sel_s1         (writeback_mux_sel_s1)

  );

  rvx_core_state rvx_core_state_instance (

      // Global signals
      .clock       (clock),
      .clock_enable(clock_enable),
      .reset_n     (reset_n),

      // Inputs
      .mret_s1     (mret_s1),
      .take_trap_s1(take_trap_s1),

      // Outputs
      .core_state_s1    (core_state_s1),
      .flush_pipeline_s1(flush_pipeline_s1)

  );

  rvx_core_trap rvx_core_trap_instance (

      // Inputs
      .ecall_s1                         (ecall_s1),
      .ebreak_s1                        (ebreak_s1),
      .global_interrupt_enable_s1       (global_interrupt_enable_s1),
      .illegal_instruction_s1           (illegal_instruction_s1),
      .instruction_access_fault_s1      (instruction_access_fault_s1),
      .interrupt_pending_s1             (interrupt_pending_s1),
      .misaligned_instruction_address_s1(misaligned_instruction_address_s1),
      .misaligned_load_s1               (misaligned_load_s1),
      .misaligned_store_s1              (misaligned_store_s1),
      .load_access_fault_s2             (load_access_fault_s2),
      .store_access_fault_s2            (store_access_fault_s2),

      // Outputs
      .take_trap_s1(take_trap_s1)

  );

  rvx_core_branch rvx_core_branch_instance (

      // Inputs
      .branch_s1  (branch_s1),
      .funct3_s1  (funct3_s1),
      .jump_s1    (jump_s1),
      .rs1_data_s1(rs1_data_s1),
      .rs2_data_s1(rs2_data_s1),

      // Outputs
      .take_branch_s1(take_branch_s1)

  );

  rvx_core_store_unit rvx_core_store_unit_instance (

      // Inputs
      .store_s1                   (store_s1),
      .funct3_s1                  (funct3_s1),
      .rs2_data_s1                (rs2_data_s1),
      .target_address_adder_1_0_s1(target_address_s1[1:0]),

      // Outputs
      .store_data_s1  (store_data_s1),
      .store_strobe_s1(store_strobe_s1)

  );

  always @(posedge clock) begin : pipeline_s1_to_s2_registers
    if (!reset_n | (clock_enable & flush_pipeline_s1)) begin
      alu_2nd_operand_sel_s2        <= 1'b0;
      alu_operation_code_s2         <= 4'b0000;
      csr_address_s2                <= 12'h000;
      csr_operation_s2              <= 3'b000;
      csr_write_request_s2          <= 1'b0;
      immediate_s2                  <= 32'h00000000;
      integer_file_write_request_s2 <= 1'b0;
      load_size_s2                  <= 2'b00;
      load_unsigned_s2              <= 1'b0;
      program_counter_s2            <= 32'h00000000;
      return_address_s2             <= 32'h00000000;
      rd_address_s2                 <= {INTEGER_FILE_ADDRESS_LENGTH{1'b0}};
      rs1_data_s2                   <= 32'h00000000;
      rs2_data_s2                   <= 32'h00000000;
      target_address_s2             <= 32'h00000000;
      writeback_mux_sel_s2          <= 3'b000;
    end
    else if (clock_enable) begin
      alu_2nd_operand_sel_s2        <= alu_2nd_operand_sel_s1;
      alu_operation_code_s2         <= alu_operation_code_s1;
      csr_address_s2                <= csr_address_s1;
      csr_operation_s2              <= csr_operation_s1;
      csr_write_request_s2          <= csr_write_request_s1;
      immediate_s2                  <= immediate_s1;
      integer_file_write_request_s2 <= integer_file_write_request_s1;
      load_size_s2                  <= load_size_s1;
      load_unsigned_s2              <= load_unsigned_s1;
      program_counter_s2            <= program_counter_s1;
      return_address_s2             <= program_counter_s1 + (compressed_s1 ? 32'd2 : 32'd4);
      rd_address_s2                 <= rd_address_s1;
      rs1_data_s2                   <= rs1_data_s1;
      rs2_data_s2                   <= rs2_data_s1;
      target_address_s2             <= target_address_s1;
      writeback_mux_sel_s2          <= writeback_mux_sel_s1;
    end
  end

  // Pipeline stage 2 - execute and writeback
  // ---------------------------------------------------------------------------

  always @* begin : writeback_output_s2_mux
    case (writeback_mux_sel_s2)
      `RVX_WB_ALU:            writeback_output_s2 = alu_output_s2;
      `RVX_WB_LOAD_UNIT:      writeback_output_s2 = load_data_s2;
      `RVX_WB_UPPER_IMM:      writeback_output_s2 = immediate_s2;
      `RVX_WB_TARGET_ADDER:   writeback_output_s2 = target_address_s2;
      `RVX_WB_CSR:            writeback_output_s2 = csr_data_out_s2;
      `RVX_WB_RETURN_ADDRESS: writeback_output_s2 = return_address_s2;
      `RVX_WB_MULDIV:         writeback_output_s2 = multiply_divide_output_s2;
      default:                writeback_output_s2 = alu_output_s2;
    endcase
  end

  rvx_core_load_unit rvx_core_load_unit_instance (

      // Inputs
      .load_size_s2         (load_size_s2),
      .load_unsigned_s2     (load_unsigned_s2),
      .memory_data_s2       (memory_data_s2),
      .target_address_1_0_s2(target_address_s2[1:0]),

      // Outputs
      .load_data_s2(load_data_s2)

  );

  rvx_core_alu rvx_core_alu_instance (

      // Inputs
      .alu_2nd_operand_sel_s2(alu_2nd_operand_sel_s2),
      .alu_operation_code_s2 (alu_operation_code_s2),
      .rs1_data_s2           (rs1_data_s2),
      .rs2_data_s2           (rs2_data_s2),
      .immediate_s2          (immediate_s2),

      // Outputs
      .alu_output_s2(alu_output_s2)

  );

  // Multiplier and Divider units (optionally enabled based on configuration)
  // ---------------------------------------------------------------------------

  generate
    if (ENABLE_ZMMUL || ENABLE_M) begin : gen_rvx_core_multiplier
      reg  [ 2:0] funct3_s2;
      wire [31:0] multiplier_output_s2;
      always @(posedge clock) begin : funct3_s2_register
        if (!reset_n | (clock_enable & flush_pipeline_s1)) begin
          funct3_s2 <= 3'b000;
        end
        else if (clock_enable) begin
          funct3_s2 <= funct3_s1;
        end
      end
      rvx_core_multiplier rvx_core_multiplier_instance (
          .funct3_s2           (funct3_s2),
          .rs1_data_s2         (rs1_data_s2),
          .rs2_data_s2         (rs2_data_s2),
          .multiplier_output_s2(multiplier_output_s2)
      );
      if (ENABLE_M) begin : gen_divider
        reg         division_s2;
        wire        divider_busy;
        wire        divider_result_valid;
        wire [31:0] divider_result;

        always @(posedge clock) begin
          if (!reset_n || (clock_enable && flush_pipeline_s1)) division_s2 <= 1'b0;
          else if (clock_enable) begin
            if (divider_result_valid)
              division_s2 <= program_counter_s1 != program_counter_s2 &&
                             writeback_mux_sel_s1 == `RVX_WB_MULDIV && funct3_s1[2] && !take_trap_s1;
            else division_s2 <= writeback_mux_sel_s1 == `RVX_WB_MULDIV && funct3_s1[2] && !take_trap_s1;
          end
        end

        rvx_core_divider rvx_core_divider_instance (
            .clock          (clock),
            .reset_n        (reset_n),
            .start_s2       (division_s2 && !divider_busy && !divider_result_valid),
            .consume_s2     (division_s2 && clock_enable),
            .operation_s2   (funct3_s2[1:0]),
            .dividend_s2    (rs1_data_s2),
            .divisor_s2     (rs2_data_s2),
            .busy_s2        (divider_busy),
            .result_valid_s2(divider_result_valid),
            .result_s2      (divider_result)
        );

        assign execution_stall_s2        = division_s2 && !divider_result_valid;
        assign multiply_divide_output_s2 = division_s2 ? divider_result : multiplier_output_s2;
      end
      else begin : gen_no_divider
        assign execution_stall_s2        = 1'b0;
        assign multiply_divide_output_s2 = multiplier_output_s2;
      end
    end
    else begin : gen_no_mdu
      assign multiply_divide_output_s2 = 32'h00000000;
      assign execution_stall_s2        = 1'b0;
    end
  endgenerate

  // Integer and CSR Register files
  // ---------------------------------------------------------------------------

  rvx_core_integer_file #(

      .ENABLE_E(ENABLE_E)

  ) rvx_core_integer_file_instance (

      // Global signals
      .clock       (clock),
      .clock_enable(clock_enable),
      .reset_n     (reset_n),

      // Read port 1
      .rs1_address_s1(rs1_address_s1),
      .rs1_data_s1   (rs1_data_s1),

      // Read port 2
      .rs2_address_s1(rs2_address_s1),
      .rs2_data_s1   (rs2_data_s1),

      // Write port
      .rd_address_s2   (rd_address_s2),
      .rd_data_s2      (writeback_output_s2),
      .write_request_s2(integer_file_write_request_s2 & ~flush_pipeline_s1 & ~load_access_fault_s2)

  );

  rvx_core_csr_file #(

      .ENABLE_E(ENABLE_E),
      .ENABLE_C(ENABLE_C),
      .ENABLE_M(ENABLE_M)

  ) rvx_core_csr_file_instance (

      // Global signals
      .clock       (clock),
      .clock_enable(clock_enable),
      .reset_n     (reset_n),

      // Inputs from pipeline stage 1
      .core_state_s1                    (core_state_s1),
      .ebreak_s1                        (ebreak_s1),
      .ecall_s1                         (ecall_s1),
      .instruction_s1                   (compressed_s1 ? {16'b0, raw_instruction_s1[15:0]} : raw_instruction_s1),
      .illegal_instruction_s1           (illegal_instruction_s1),
      .instruction_access_fault_s1      (instruction_access_fault_s1),
      .instruction_fault_address_s1     (instruction_fault_address_s1),
      .irq_external_s1                  (irq_external),
      .irq_software_s1                  (irq_software),
      .irq_timer_s1                     (irq_timer),
      .timer_s1                         (timer),
      .misaligned_instruction_address_s1(misaligned_instruction_address_s1),
      .misaligned_load_s1               (misaligned_load_s1),
      .misaligned_store_s1              (misaligned_store_s1),
      .program_counter_s1               (program_counter_s1),
      .next_program_counter_s1          (next_program_counter_s1),
      .take_trap_s1                     (take_trap_s1),
      .target_address_s1                (target_address_s1),

      // Inputs from pipeline stage 2
      .csr_address_s2       (csr_address_s2),
      .csr_operation_s2     (csr_operation_s2),
      .csr_write_request_s2 (csr_write_request_s2 & ~flush_pipeline_s1),
      .immediate_4_0_s2     (immediate_s2[4:0]),
      .load_access_fault_s2 (load_access_fault_s2),
      .program_counter_s2   (program_counter_s2),
      .rs1_data_s2          (rs1_data_s2),
      .store_access_fault_s2(store_access_fault_s2),
      .target_address_s2    (target_address_s2),

      // Data output
      .csr_data_out_s2(csr_data_out_s2),

      // Outputs to pipeline stage 1
      .exception_address_s1      (exception_address_s1),
      .global_interrupt_enable_s1(global_interrupt_enable_s1),
      .interrupt_pending_s1      (interrupt_pending_s1),
      .machine_mode_s1           (machine_mode_s1),
      .counter_enable_s1         (counter_enable_s1),
      .trap_handler_address_s1   (trap_handler_address_s1)

  );

endmodule
