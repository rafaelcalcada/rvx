// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

`include "rvx_constants.vh"

module rvx_core_decoder #(

    parameter ENABLE_E     = 0,
    parameter ENABLE_M     = 0,
    parameter ENABLE_ZMMUL = 0

) (

    input wire [31:0] instruction_s1,
    input wire        machine_mode_s1,
    input wire [ 2:0] counter_enable_s1,

    output wire [3:0] alu_operation_code_s1,
    output wire       alu_2nd_operand_sel_s1,
    output wire       branch_s1,
    output wire [2:0] csr_operation_s1,
    output wire       csr_write_request_s1,
    output wire       ebreak_s1,
    output wire       ecall_s1,
    output reg  [2:0] immediate_type_s1,
    output wire       illegal_instruction_s1,
    output wire       integer_file_write_request_s1,
    output wire       jump_s1,
    output wire [1:0] load_size_s1,
    output wire       load_s1,
    output wire       load_unsigned_s1,
    output wire       mret_s1,
    output wire       store_s1,
    output wire       target_address_sel_s1,
    output reg  [2:0] writeback_mux_sel_s1,
    output wire       wfi_s1

);

  // Instruction fields decoding
  // ---------------------------------------------------------------------------

  wire [6:0] opcode = instruction_s1[6:0];
  wire [2:0] funct3 = instruction_s1[14:12];
  wire [6:0] funct7 = instruction_s1[31:25];
  wire [4:0] rs1_address = instruction_s1[19:15];
  wire [4:0] rs2_address = instruction_s1[24:20];
  wire [4:0] rd_address = instruction_s1[11:7];

  // Instruction type decoding
  // ---------------------------------------------------------------------------

  wire       branch_type = opcode == `RISCV_OPCODE_BRANCH;
  wire       jal_type = opcode == `RISCV_OPCODE_JAL;
  wire       jalr_type = opcode == `RISCV_OPCODE_JALR;
  wire       auipc_type = opcode == `RISCV_OPCODE_AUIPC;
  wire       lui_type = opcode == `RISCV_OPCODE_LUI;
  wire       load_type = opcode == `RISCV_OPCODE_LOAD;
  wire       store_type = opcode == `RISCV_OPCODE_STORE;
  wire       system_type = opcode == `RISCV_OPCODE_SYSTEM;
  wire       op_type = opcode == `RISCV_OPCODE_OP;
  wire       op_imm_type = opcode == `RISCV_OPCODE_OP_IMM;
  wire       misc_mem_type = opcode == `RISCV_OPCODE_MISC_MEM;

  // RV32I instructions decoding (excluding fence, load/store, branch, jumps)
  // ---------------------------------------------------------------------------

  wire       addi = op_imm_type & funct3 == `RISCV_FUNCT3_ADDI;
  wire       slti = op_imm_type & funct3 == `RISCV_FUNCT3_SLTI;
  wire       sltiu = op_imm_type & funct3 == `RISCV_FUNCT3_SLTIU;
  wire       andi = op_imm_type & funct3 == `RISCV_FUNCT3_ANDI;
  wire       ori = op_imm_type & funct3 == `RISCV_FUNCT3_ORI;
  wire       xori = op_imm_type & funct3 == `RISCV_FUNCT3_XORI;
  wire       slli = op_imm_type & funct3 == `RISCV_FUNCT3_SLLI & funct7 == `RISCV_FUNCT7_SLLI;
  wire       srli = op_imm_type & funct3 == `RISCV_FUNCT3_SRLI & funct7 == `RISCV_FUNCT7_SRLI;
  wire       srai = op_imm_type & funct3 == `RISCV_FUNCT3_SRAI & funct7 == `RISCV_FUNCT7_SRAI;
  wire       add = op_type & funct3 == `RISCV_FUNCT3_ADD & funct7 == `RISCV_FUNCT7_ADD;
  wire       sub = op_type & funct3 == `RISCV_FUNCT3_SUB & funct7 == `RISCV_FUNCT7_SUB;
  wire       slt = op_type & funct3 == `RISCV_FUNCT3_SLT & funct7 == `RISCV_FUNCT7_SLT;
  wire       sltu = op_type & funct3 == `RISCV_FUNCT3_SLTU & funct7 == `RISCV_FUNCT7_SLTU;
  wire       is_and = op_type & funct3 == `RISCV_FUNCT3_AND & funct7 == `RISCV_FUNCT7_AND;
  wire       is_or = op_type & funct3 == `RISCV_FUNCT3_OR & funct7 == `RISCV_FUNCT7_OR;
  wire       is_xor = op_type & funct3 == `RISCV_FUNCT3_XOR & funct7 == `RISCV_FUNCT7_XOR;
  wire       sll = op_type & funct3 == `RISCV_FUNCT3_SLL & funct7 == `RISCV_FUNCT7_SLL;
  wire       srl = op_type & funct3 == `RISCV_FUNCT3_SRL & funct7 == `RISCV_FUNCT7_SRL;
  wire       sra = op_type & funct3 == `RISCV_FUNCT3_SRA & funct7 == `RISCV_FUNCT7_SRA;

  // Multiplication instructions decoding
  // ---------------------------------------------------------------------------

  reg        mul;
  reg        mulh;
  reg        mulhsu;
  reg        mulhu;

  always @* begin
    if (ENABLE_ZMMUL || ENABLE_M) begin
      mul    = op_type & funct3 == `RISCV_FUNCT3_MUL & funct7 == `RISCV_FUNCT7_MUL;
      mulh   = op_type & funct3 == `RISCV_FUNCT3_MULH & funct7 == `RISCV_FUNCT7_MULH;
      mulhsu = op_type & funct3 == `RISCV_FUNCT3_MULHSU & funct7 == `RISCV_FUNCT7_MULHSU;
      mulhu  = op_type & funct3 == `RISCV_FUNCT3_MULHU & funct7 == `RISCV_FUNCT7_MULHU;
    end
    else begin
      mul    = 1'b0;
      mulh   = 1'b0;
      mulhsu = 1'b0;
      mulhu  = 1'b0;
    end
  end

  // Division instructions decoding
  // ---------------------------------------------------------------------------

  reg div;
  reg divu;
  reg rem;
  reg remu;

  always @* begin
    if (ENABLE_M) begin
      div  = op_type & funct3 == `RISCV_FUNCT3_DIV & funct7 == `RISCV_FUNCT7_DIV;
      divu = op_type & funct3 == `RISCV_FUNCT3_DIVU & funct7 == `RISCV_FUNCT7_DIVU;
      rem  = op_type & funct3 == `RISCV_FUNCT3_REM & funct7 == `RISCV_FUNCT7_REM;
      remu = op_type & funct3 == `RISCV_FUNCT3_REMU & funct7 == `RISCV_FUNCT7_REMU;
    end
    else begin
      div  = 1'b0;
      divu = 1'b0;
      rem  = 1'b0;
      remu = 1'b0;
    end
  end

  // Zicsr instructions decoding
  // ---------------------------------------------------------------------------

  wire csr_type = system_type & funct3 != 3'b000 & funct3 != 3'b100;
  wire csr_write = csr_type & (funct3[1:0] == `RVX_CSR_OPERATION_RW | rs1_address != 5'b0);
  reg csr_implemented_s1;

  always @* begin
    case (instruction_s1[31:20])
      `RISCV_CSR_MVENDORID_ADDR, `RISCV_CSR_MARCHID_ADDR, `RISCV_CSR_MIMPID_ADDR,
      `RISCV_CSR_MHARTID_ADDR, `RISCV_CSR_MCONFIGPTR_ADDR,
      `RISCV_CSR_UCYCLE_ADDR, `RISCV_CSR_UCYCLEH_ADDR, `RISCV_CSR_UTIME_ADDR,
      `RISCV_CSR_UTIMEH_ADDR, `RISCV_CSR_UINSTRET_ADDR, `RISCV_CSR_UINSTRETH_ADDR,
      `RISCV_CSR_MSTATUS_ADDR, `RISCV_CSR_MSTATUSH_ADDR, `RISCV_CSR_MISA_ADDR,
      `RISCV_CSR_MIE_ADDR, `RISCV_CSR_MTVEC_ADDR, `RISCV_CSR_MCOUNTEREN_ADDR,
      `RISCV_CSR_MENVCFG_ADDR, `RISCV_CSR_MENVCFGH_ADDR, `RISCV_CSR_MSCRATCH_ADDR,
      `RISCV_CSR_MEPC_ADDR, `RISCV_CSR_MCAUSE_ADDR, `RISCV_CSR_MTVAL_ADDR,
      `RISCV_CSR_MIP_ADDR, `RISCV_CSR_MCYCLE_ADDR, `RISCV_CSR_MCYCLEH_ADDR,
      `RISCV_CSR_MINSTRET_ADDR, `RISCV_CSR_MINSTRETH_ADDR, `RVX_CSR_CLOCK_FREQUENCY_ADDR:
        csr_implemented_s1 = 1'b1;
      // Absent machine HPM event and counter registers are accessible but hardwired to zero.
      default: csr_implemented_s1 = (instruction_s1[31:20] >= 12'h323 && instruction_s1[31:20] <= 12'h33f) ||
          (instruction_s1[31:20] >= 12'hb03 && instruction_s1[31:20] <= 12'hb1f) ||
          (instruction_s1[31:20] >= 12'hb83 && instruction_s1[31:20] <= 12'hb9f);
    endcase
  end

  wire user_counter = instruction_s1[31:20] == `RISCV_CSR_UCYCLE_ADDR ||
      instruction_s1[31:20] == `RISCV_CSR_UCYCLEH_ADDR ||
      instruction_s1[31:20] == `RISCV_CSR_UTIME_ADDR ||
      instruction_s1[31:20] == `RISCV_CSR_UTIMEH_ADDR ||
      instruction_s1[31:20] == `RISCV_CSR_UINSTRET_ADDR ||
      instruction_s1[31:20] == `RISCV_CSR_UINSTRETH_ADDR;
  wire counter_disabled = user_counter && !counter_enable_s1[instruction_s1[21:20]];
  wire illegal_csr = csr_type & (~csr_implemented_s1 |
      (instruction_s1[31:30] == 2'b11 & csr_write) |
      (!machine_mode_s1 & (instruction_s1[29:28] != 2'b00 | counter_disabled)));

  // System instructions decoding
  // ---------------------------------------------------------------------------

  assign ecall_s1 = system_type & funct3 == `RISCV_FUNCT3_ECALL & funct7 == `RISCV_FUNCT7_ECALL &
      rs1_address == `RISCV_RS1_ECALL & rs2_address == `RISCV_RS2_ECALL & rd_address == `RISCV_RD_ECALL;

  assign ebreak_s1 = system_type & funct3 == `RISCV_FUNCT3_EBREAK & funct7 == `RISCV_FUNCT7_EBREAK &
      rs1_address == `RISCV_RS1_EBREAK & rs2_address == `RISCV_RS2_EBREAK & rd_address == `RISCV_RD_EBREAK;

  assign mret_s1 = system_type & funct3 == `RISCV_FUNCT3_MRET & funct7 == `RISCV_FUNCT7_MRET &
      rs1_address == `RISCV_RS1_MRET & rs2_address == `RISCV_RS2_MRET & rd_address == `RISCV_RD_MRET;

  assign wfi_s1 = system_type & funct3 == `RISCV_FUNCT3_WFI & funct7 == `RISCV_FUNCT7_WFI &
      rs1_address == `RISCV_RS1_WFI & rs2_address == `RISCV_RS2_WFI & rd_address == `RISCV_RD_WFI;

  // Misc-mem instructions decoding
  // ---------------------------------------------------------------------------

  wire fence = misc_mem_type & funct3 == `RISCV_FUNCT3_FENCE;

  // Illegal instruction detection
  // ---------------------------------------------------------------------------

  wire illegal_rs1_addr = ENABLE_E ?
      rs1_address[4] & (op_type | op_imm_type | load_type | jalr_type | store_type | branch_type | (csr_type && (funct3[2] == 1'b0))) :
      1'b0;
  wire illegal_rs2_addr = ENABLE_E ?
      rs2_address[4] & (op_type | store_type | branch_type) :
      1'b0;
  wire illegal_rd_addr  = ENABLE_E ?
      rd_address[4]  & (op_type | op_imm_type | load_type | jalr_type | lui_type | auipc_type | jal_type | csr_type) :
      1'b0;

  wire illegal_store = store_type & (funct3[2] == 1'b1 || funct3[1:0] == 2'b11);
  wire illegal_load = load_type & (funct3 == 3'b011 || funct3 == 3'b110 || funct3 == 3'b111);
  wire illegal_jalr = jalr_type & funct3 != 3'b000;
  wire illegal_branch = branch_type & (funct3 == 3'b010 || funct3 == 3'b011);
  wire illegal_op = op_type & ~(add | sub | slt | sltu | is_and | is_or | is_xor | sll | srl | sra | mul | mulh |
                                mulhsu | mulhu | div | divu | rem | remu);
  wire illegal_op_imm = op_imm_type & ~(addi | slti | sltiu | andi | ori | xori | slli | srli | srai);
  wire illegal_system = system_type & ~(csr_type | ecall_s1 | ebreak_s1 | mret_s1 | wfi_s1);
  wire illegal_misc_mem = misc_mem_type & ~fence;
  wire unknown_type = ~(branch_type | jal_type | jalr_type | auipc_type | lui_type | load_type | store_type |
                        system_type | op_type | op_imm_type | misc_mem_type);

  assign illegal_instruction_s1 = unknown_type | illegal_store | illegal_load | illegal_jalr | illegal_branch |
      illegal_op | illegal_op_imm | illegal_system | illegal_misc_mem | illegal_csr | illegal_rs1_addr | illegal_rs2_addr | illegal_rd_addr |
      (!machine_mode_s1 & (mret_s1 | wfi_s1));

  // Load and Store instructions decoding
  // ---------------------------------------------------------------------------

  assign load_s1 = load_type & ~illegal_load;
  assign store_s1 = store_type & ~illegal_store;

  // Jump and Branch instructions decoding
  // ---------------------------------------------------------------------------

  assign branch_s1 = branch_type & !illegal_branch;
  assign jump_s1 = jal_type | (jalr_type & !illegal_jalr);

  // Control signals generation
  // ---------------------------------------------------------------------------

  assign alu_operation_code_s1[2:0] = funct3;
  assign alu_operation_code_s1[3] = funct7[5] & ~(addi | slti | sltiu | andi | ori | xori);
  assign load_size_s1 = funct3[1:0];
  assign load_unsigned_s1 = funct3[2];
  assign alu_2nd_operand_sel_s1 = opcode[5];
  assign target_address_sel_s1 = load_type | store_type | jalr_type;
  assign integer_file_write_request_s1 = lui_type | auipc_type | jalr_type | jal_type | op_type | op_imm_type |
      load_type | csr_type;
  assign csr_write_request_s1 = csr_write;
  assign csr_operation_s1 = funct3;

  always @* begin : writeback_mux_sel_decoding
    if ((op_type == 1'b1 && {funct7[6], funct7[4:0]} == 6'b000000) || op_imm_type == 1'b1)
      writeback_mux_sel_s1 = `RVX_WB_ALU;
    else if (load_type == 1'b1) writeback_mux_sel_s1 = `RVX_WB_LOAD_UNIT;
    else if (jal_type == 1'b1 || jalr_type == 1'b1) writeback_mux_sel_s1 = `RVX_WB_RETURN_ADDRESS;
    else if (lui_type == 1'b1) writeback_mux_sel_s1 = `RVX_WB_UPPER_IMM;
    else if (auipc_type == 1'b1) writeback_mux_sel_s1 = `RVX_WB_TARGET_ADDER;
    else if (csr_type == 1'b1) writeback_mux_sel_s1 = `RVX_WB_CSR;
    else if ((ENABLE_ZMMUL || ENABLE_M) && op_type == 1'b1 && funct7 == `RISCV_FUNCT7_MUL)
      writeback_mux_sel_s1 = `RVX_WB_MULDIV;
    else writeback_mux_sel_s1 = `RVX_WB_ALU;
  end

  always @* begin : immediate_type_decoding
    if (op_imm_type == 1'b1 || load_type == 1'b1 || jalr_type == 1'b1) immediate_type_s1 = `RISCV_I_TYPE_IMMEDIATE;
    else if (store_type == 1'b1) immediate_type_s1 = `RISCV_S_TYPE_IMMEDIATE;
    else if (branch_type == 1'b1) immediate_type_s1 = `RISCV_B_TYPE_IMMEDIATE;
    else if (jal_type == 1'b1) immediate_type_s1 = `RISCV_J_TYPE_IMMEDIATE;
    else if (lui_type == 1'b1 || auipc_type == 1'b1) immediate_type_s1 = `RISCV_U_TYPE_IMMEDIATE;
    else if (csr_type == 1'b1) immediate_type_s1 = `RISCV_CSR_TYPE_IMMEDIATE;
    else immediate_type_s1 = `RISCV_I_TYPE_IMMEDIATE;
  end

endmodule
