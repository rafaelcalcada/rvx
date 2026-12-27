// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

`include "rvx_constants.vh"

module rvx_core_csr_file #(

    parameter ENABLE_E = 0,
    parameter ENABLE_C = 0,
    parameter ENABLE_M = 0

) (

    // Global signals
    input wire clock,
    input wire clock_enable,
    input wire reset_n,

    // From pipeline stage 1
    input wire [ 3:0] core_state_s1,
    input wire        ebreak_s1,
    input wire        ecall_s1,
    input wire [31:0] instruction_s1,
    input wire        illegal_instruction_s1,
    input wire        instruction_access_fault_s1,
    input wire [31:0] instruction_fault_address_s1,
    input wire        irq_external_s1,
    input wire        irq_software_s1,
    input wire        irq_timer_s1,
    input wire [63:0] timer_s1,
    input wire        misaligned_instruction_address_s1,
    input wire        misaligned_load_s1,
    input wire        misaligned_store_s1,
    input wire [31:0] program_counter_s1,
    input wire [31:0] next_program_counter_s1,
    input wire        take_trap_s1,
    input wire [31:0] target_address_s1,

    // From pipeline stage 2
    input wire [11:0] csr_address_s2,
    input wire [ 2:0] csr_operation_s2,
    input wire        csr_write_request_s2,
    input wire [ 4:0] immediate_4_0_s2,
    input wire        load_access_fault_s2,
    input wire [31:0] program_counter_s2,
    input wire [31:0] rs1_data_s2,
    input wire        store_access_fault_s2,
    input wire [31:0] target_address_s2,

    // Data output
    output reg [31:0] csr_data_out_s2,

    // Trap, exception and interrupt handling signals
    output wire [31:0] exception_address_s1,
    output wire        global_interrupt_enable_s1,
    output wire        interrupt_pending_s1,
    output reg         machine_mode_s1,
    output wire [ 2:0] counter_enable_s1,
    output wire [31:0] trap_handler_address_s1

);

  reg         instruction_retired;
  wire [31:0] interrupt_address_offset;
  wire [31:0] csr_data_mask;

  reg  [31:0] csr_clock_frequency;  // RVX Clock Frequency Register (custom CSR)
  wire [31:0] csr_misa;
  wire [31:0] csr_mstatus;
  reg         csr_mstatus_mie;
  reg         csr_mstatus_mpie;
  reg         csr_mstatus_mpp;
  reg         csr_mstatus_mprv;
  reg         csr_mstatus_tw;
  reg  [ 2:0] csr_mcounteren;
  wire [31:0] csr_mie;
  reg         csr_mie_meie;
  reg         csr_mie_msie;
  reg         csr_mie_mtie;
  wire [31:0] csr_mip;
  reg         csr_mip_meip;
  reg         csr_mip_msip;
  reg         csr_mip_mtip;
  reg  [31:0] csr_mepc;
  reg  [31:0] csr_mtvec;
  reg  [31:0] csr_mcause;
  reg  [ 4:0] csr_mcause_code;
  reg         csr_mcause_interrupt_flag;
  reg  [31:0] csr_mtval;
  reg  [31:0] csr_mscratch;
  reg  [63:0] csr_minstret;
  reg  [63:0] csr_mcycle;
  reg  [63:0] csr_utime;
  reg  [31:0] csr_write_data;
  wire        data_access_fault_s2;

  assign data_access_fault_s2 = load_access_fault_s2 | store_access_fault_s2;

  assign csr_data_mask = csr_operation_s2[2] == 1'b1 ? {27'b0, immediate_4_0_s2} : rs1_data_s2;

  assign interrupt_address_offset = {{25{1'b0}}, csr_mcause_code, 2'b00};

  assign trap_handler_address_s1 = (csr_mtvec[1:0] == 2'b01 && csr_mcause_interrupt_flag) ?
      {csr_mtvec[31:2], 2'b00} + interrupt_address_offset : {csr_mtvec[31:2], 2'b00};

  assign interrupt_pending_s1 = (csr_mie_meie & csr_mip_meip) | (csr_mie_mtie & csr_mip_mtip) |
      (csr_mie_msie & csr_mip_msip);

  assign global_interrupt_enable_s1 = !machine_mode_s1 | csr_mstatus_mie;
  assign counter_enable_s1 = csr_mcounteren;

  assign exception_address_s1 = csr_mepc;

  assign csr_misa = 32'h40100000 | (ENABLE_E ? 32'h00000010 : 32'h00000100) | (ENABLE_C ? 32'h00000004 : 32'h00000000) |
      (ENABLE_M ? 32'h00001000 : 32'h00000000);

  assign csr_mstatus = {
    10'b0,
    csr_mstatus_tw,
    3'b0,
    csr_mstatus_mprv,
    4'b0,
    {2{csr_mstatus_mpp}},
    3'b0,
    csr_mstatus_mpie,  // M-mode Prior Global Interrupt Enable
    3'b0,
    csr_mstatus_mie,  // M-mode Global Interrupt Enable
    3'b0
  };

  assign csr_mie = {
    20'b0,
    csr_mie_meie,  // M-mode External Interrupt Enable
    3'b0,
    csr_mie_mtie,  // M-mode Timer Interrupt Enable
    3'b0,
    csr_mie_msie,  // M-mode Software Interrupt Enable
    3'b0
  };

  assign csr_mip = {
    20'b0,
    csr_mip_meip,  // M-mode External Interrupt Pending
    3'b0,
    csr_mip_mtip,  // M-mode Timer Interrupt Pending
    3'b0,
    csr_mip_msip,  // M-mode Software Interrupt Pending
    3'b0
  };

  always @* begin : csr_write_data_mux
    case (csr_operation_s2[1:0])
      `RVX_CSR_OPERATION_RW: csr_write_data = csr_data_mask;
      `RVX_CSR_OPERATION_RS: csr_write_data = csr_data_out_s2 | csr_data_mask;
      `RVX_CSR_OPERATION_RC: csr_write_data = csr_data_out_s2 & ~csr_data_mask;
      default:               csr_write_data = csr_data_out_s2;
    endcase
  end

  always @* begin : csr_data_out_mux
    case (csr_address_s2)
      `RISCV_CSR_MARCHID_ADDR:       csr_data_out_s2 = 32'h00000018;  // RVX microarchitecture ID
      `RISCV_CSR_MIMPID_ADDR:        csr_data_out_s2 = 32'h00000007;  // Version 4
      `RISCV_CSR_UCYCLE_ADDR:        csr_data_out_s2 = csr_mcycle[31:0];
      `RISCV_CSR_UCYCLEH_ADDR:       csr_data_out_s2 = csr_mcycle[63:32];
      `RISCV_CSR_UTIME_ADDR:         csr_data_out_s2 = csr_utime[31:0];
      `RISCV_CSR_UTIMEH_ADDR:        csr_data_out_s2 = csr_utime[63:32];
      `RISCV_CSR_UINSTRET_ADDR:      csr_data_out_s2 = csr_minstret[31:0];
      `RISCV_CSR_UINSTRETH_ADDR:     csr_data_out_s2 = csr_minstret[63:32];
      `RISCV_CSR_MSTATUS_ADDR:       csr_data_out_s2 = csr_mstatus;
      `RISCV_CSR_MSTATUSH_ADDR:      csr_data_out_s2 = 32'h00000000;
      `RISCV_CSR_MISA_ADDR:          csr_data_out_s2 = csr_misa;
      `RISCV_CSR_MIE_ADDR:           csr_data_out_s2 = csr_mie;
      `RISCV_CSR_MTVEC_ADDR:         csr_data_out_s2 = csr_mtvec;
      `RISCV_CSR_MCOUNTEREN_ADDR:    csr_data_out_s2 = {29'b0, csr_mcounteren};
      `RISCV_CSR_MENVCFG_ADDR:       csr_data_out_s2 = 32'h00000000;
      `RISCV_CSR_MENVCFGH_ADDR:      csr_data_out_s2 = 32'h00000000;
      `RISCV_CSR_MSCRATCH_ADDR:      csr_data_out_s2 = csr_mscratch;
      `RISCV_CSR_MEPC_ADDR:          csr_data_out_s2 = csr_mepc;
      `RISCV_CSR_MCAUSE_ADDR:        csr_data_out_s2 = csr_mcause;
      `RISCV_CSR_MTVAL_ADDR:         csr_data_out_s2 = csr_mtval;
      `RISCV_CSR_MIP_ADDR:           csr_data_out_s2 = csr_mip;
      `RISCV_CSR_MCYCLE_ADDR:        csr_data_out_s2 = csr_mcycle[31:0];
      `RISCV_CSR_MCYCLEH_ADDR:       csr_data_out_s2 = csr_mcycle[63:32];
      `RISCV_CSR_MINSTRET_ADDR:      csr_data_out_s2 = csr_minstret[31:0];
      `RISCV_CSR_MINSTRETH_ADDR:     csr_data_out_s2 = csr_minstret[63:32];
      `RVX_CSR_CLOCK_FREQUENCY_ADDR: csr_data_out_s2 = csr_clock_frequency;  // RVX Clock Frequency Register
      default:                       csr_data_out_s2 = 32'h00000000;
    endcase
  end

  always @(posedge clock) begin : csr_clock_frequency_update
    if (!reset_n) csr_clock_frequency <= 32'h00000000;
    else if (clock_enable && csr_address_s2 == `RVX_CSR_CLOCK_FREQUENCY_ADDR && csr_write_request_s2)
      csr_clock_frequency <= csr_write_data;
  end

  always @(posedge clock) begin : csr_mstatus_update
    if (!reset_n) begin
      csr_mstatus_mie  <= 1'b0;
      csr_mstatus_mpie <= 1'b1;
      csr_mstatus_mpp  <= 1'b1;
      csr_mstatus_mprv <= 1'b0;
      csr_mstatus_tw   <= 1'b0;
      machine_mode_s1  <= 1'b1;
    end
    else if (clock_enable) begin
      if (core_state_s1 == `RVX_STATE_TRAP_RETURN) begin
        csr_mstatus_mie  <= csr_mstatus_mpie;
        csr_mstatus_mpie <= 1'b1;
        machine_mode_s1  <= csr_mstatus_mpp;
        csr_mstatus_mpp  <= 1'b0;
        if (!csr_mstatus_mpp) csr_mstatus_mprv <= 1'b0;
      end
      else if (core_state_s1 == `RVX_STATE_TRAP_TAKEN) begin
        csr_mstatus_mpie <= csr_mstatus_mie;
        csr_mstatus_mie  <= 1'b0;
        csr_mstatus_mpp  <= machine_mode_s1;
        machine_mode_s1  <= 1'b1;
      end
      else if (core_state_s1 == `RVX_STATE_OPERATING && csr_address_s2 == `RISCV_CSR_MSTATUS_ADDR &&
               csr_write_request_s2) begin
        csr_mstatus_mie  <= csr_write_data[3];
        csr_mstatus_mpie <= csr_write_data[7];
        csr_mstatus_mpp  <= csr_write_data[12:11] == 2'b11;
        csr_mstatus_mprv <= csr_write_data[17];
        csr_mstatus_tw   <= csr_write_data[21];
      end
    end
  end

  always @(posedge clock) begin : csr_mcounteren_update
    if (!reset_n) csr_mcounteren <= 3'b000;
    else if (clock_enable && csr_address_s2 == `RISCV_CSR_MCOUNTEREN_ADDR && csr_write_request_s2)
      csr_mcounteren <= csr_write_data[2:0];
  end

  always @(posedge clock) begin : csr_mie_update
    if (!reset_n) begin
      csr_mie_meie <= 1'b0;
      csr_mie_mtie <= 1'b0;
      csr_mie_msie <= 1'b0;
    end
    else if (clock_enable & csr_address_s2 == `RISCV_CSR_MIE_ADDR && csr_write_request_s2) begin
      csr_mie_meie <= csr_write_data[11];
      csr_mie_mtie <= csr_write_data[7];
      csr_mie_msie <= csr_write_data[3];
    end
  end

  always @(posedge clock) begin : csr_mip_update
    if (!reset_n) begin
      csr_mip_meip <= 1'b0;
      csr_mip_mtip <= 1'b0;
      csr_mip_msip <= 1'b0;
    end
    else begin
      csr_mip_meip <= irq_external_s1;
      csr_mip_mtip <= irq_timer_s1;
      csr_mip_msip <= irq_software_s1;
    end
  end

  always @(posedge clock) begin : csr_mepc_update
    if (!reset_n) csr_mepc <= 32'h00000000;
    else if (clock_enable) begin
      if (core_state_s1 == `RVX_STATE_OPERATING && take_trap_s1)
        csr_mepc <= data_access_fault_s2 ? program_counter_s2 : program_counter_s1;
      else if (core_state_s1 == `RVX_STATE_OPERATING && csr_address_s2 == `RISCV_CSR_MEPC_ADDR && csr_write_request_s2)
        csr_mepc <= {csr_write_data[31:2], (ENABLE_C && csr_write_data[1]), 1'b0};
    end
  end

  always @(posedge clock) begin : csr_mscratch_update
    if (!reset_n) csr_mscratch <= 32'h00000000;
    else if (clock_enable & csr_address_s2 == `RISCV_CSR_MSCRATCH_ADDR && csr_write_request_s2)
      csr_mscratch <= csr_write_data;
  end

  always @(posedge clock) begin : csr_mcycle_update
    if (!reset_n) csr_mcycle <= 64'b0;
    else begin
      if (clock_enable & csr_address_s2 == `RISCV_CSR_MCYCLE_ADDR && csr_write_request_s2)
        csr_mcycle <= {csr_mcycle[63:32], csr_write_data};
      else if (clock_enable & csr_address_s2 == `RISCV_CSR_MCYCLEH_ADDR && csr_write_request_s2)
        csr_mcycle <= {csr_write_data, csr_mcycle[31:0]};
      else csr_mcycle <= csr_mcycle + 1;
    end
  end

  always @(posedge clock) begin : instruction_retirement
    if (!reset_n) instruction_retired <= 1'b0;
    else if (clock_enable) instruction_retired <= (core_state_s1 == `RVX_STATE_OPERATING) & ~take_trap_s1;
  end

  always @(posedge clock) begin : csr_minstret_update
    if (!reset_n) csr_minstret <= 64'b0;
    else if (clock_enable) begin
      if (csr_address_s2 == `RISCV_CSR_MINSTRET_ADDR && csr_write_request_s2) begin
        csr_minstret <= {csr_minstret[63:32], csr_write_data};
      end
      else if (csr_address_s2 == `RISCV_CSR_MINSTRETH_ADDR && csr_write_request_s2) begin
        csr_minstret <= {csr_write_data, csr_minstret[31:0]};
      end
      else begin
        if (instruction_retired && !data_access_fault_s2) csr_minstret <= csr_minstret + 1;
        else csr_minstret <= csr_minstret;
      end
    end
  end

  always @(posedge clock) begin : csr_utime_update
    csr_utime <= timer_s1;
  end

  always @(posedge clock) begin : csr_mcause_update
    if (!reset_n) csr_mcause <= 32'h00000000;
    else if (clock_enable) begin
      if (core_state_s1 == `RVX_STATE_TRAP_TAKEN) csr_mcause <= {csr_mcause_interrupt_flag, 26'b0, csr_mcause_code};
      else
          if (core_state_s1 == `RVX_STATE_OPERATING && csr_address_s2 == `RISCV_CSR_MCAUSE_ADDR && csr_write_request_s2)
        csr_mcause <= csr_write_data;
    end
  end

  always @(posedge clock) begin : csr_mcause_code_update
    if (!reset_n) begin
      csr_mcause_code           <= 5'd0;
      csr_mcause_interrupt_flag <= 1'b0;
    end
    if (clock_enable & core_state_s1 == `RVX_STATE_OPERATING) begin
      if (load_access_fault_s2) begin
        csr_mcause_code           <= 5'd5;
        csr_mcause_interrupt_flag <= 1'b0;
      end
      else if (store_access_fault_s2) begin
        csr_mcause_code           <= 5'd7;
        csr_mcause_interrupt_flag <= 1'b0;
      end
      else if (instruction_access_fault_s1) begin
        csr_mcause_code           <= 5'd1;
        csr_mcause_interrupt_flag <= 1'b0;
      end
      // An illegal instruction has no defined behavior, so it cannot also raise an exception as a jump or load/store
      else if (illegal_instruction_s1) begin
        csr_mcause_code           <= 5'd2;
        csr_mcause_interrupt_flag <= 1'b0;
      end
      else if (misaligned_instruction_address_s1) begin
        csr_mcause_code           <= 5'd0;
        csr_mcause_interrupt_flag <= 1'b0;
      end
      else if (ebreak_s1) begin
        csr_mcause_code           <= 5'd3;
        csr_mcause_interrupt_flag <= 1'b0;
      end
      else if (ecall_s1) begin
        csr_mcause_code           <= machine_mode_s1 ? 5'd11 : 5'd8;
        csr_mcause_interrupt_flag <= 1'b0;
      end
      else if (misaligned_load_s1) begin
        csr_mcause_code           <= 5'd4;
        csr_mcause_interrupt_flag <= 1'b0;
      end
      else if (misaligned_store_s1) begin
        csr_mcause_code           <= 5'd6;
        csr_mcause_interrupt_flag <= 1'b0;
      end
      else if (global_interrupt_enable_s1 & csr_mie_meie & csr_mip_meip) begin
        csr_mcause_code           <= 5'd11;
        csr_mcause_interrupt_flag <= 1'b1;
      end
      else if (global_interrupt_enable_s1 & csr_mie_msie & csr_mip_msip) begin
        csr_mcause_code           <= 5'd3;
        csr_mcause_interrupt_flag <= 1'b1;
      end
      else if (global_interrupt_enable_s1 & csr_mie_mtie & csr_mip_mtip) begin
        csr_mcause_code           <= 5'd7;
        csr_mcause_interrupt_flag <= 1'b1;
      end
    end
  end

  always @(posedge clock) begin : csr_mtval_update
    if (!reset_n) csr_mtval <= 32'h00000000;
    else if (clock_enable) begin
      if (core_state_s1 == `RVX_STATE_OPERATING && take_trap_s1) begin
        if (data_access_fault_s2) csr_mtval <= target_address_s2;
        else if (instruction_access_fault_s1) csr_mtval <= instruction_fault_address_s1;
        else if (illegal_instruction_s1) csr_mtval <= instruction_s1;
        else if (misaligned_instruction_address_s1) csr_mtval <= next_program_counter_s1;
        else if (ebreak_s1) csr_mtval <= program_counter_s1;
        else if (misaligned_load_s1 | misaligned_store_s1) csr_mtval <= target_address_s1;
        else csr_mtval <= 32'h00000000;
      end
      else if (core_state_s1 == `RVX_STATE_OPERATING && csr_address_s2 == `RISCV_CSR_MTVAL_ADDR && csr_write_request_s2)
        csr_mtval <= csr_write_data;
    end
  end

  always @(posedge clock) begin : csr_mtvec_update
    if (!reset_n) csr_mtvec <= 32'h00000000;
    else if (clock_enable & csr_address_s2 == `RISCV_CSR_MTVEC_ADDR && csr_write_request_s2)
      csr_mtvec <= {csr_write_data[31:2], 1'b0, csr_write_data[0]};
  end

endmodule
