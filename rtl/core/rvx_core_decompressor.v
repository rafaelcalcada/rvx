// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

`include "rvx_constants.vh"

module rvx_core_decompressor (

    input  wire [31:0] instruction,
    output reg  [31:0] decompressed

);

  // Bits [1:0] select the compressed quadrant, or a 32-bit instruction.
  localparam [1:0] C_QUADRANT_0 = 2'b00;
  localparam [1:0] C_QUADRANT_1 = 2'b01;
  localparam [1:0] C_QUADRANT_2 = 2'b10;
  localparam [1:0] UNCOMPRESSED = 2'b11;

  // Bits [15:13] are interpreted within the selected quadrant.
  localparam [2:0] C_FUNCT3_ADDI4SPN = 3'b000;
  localparam [2:0] C_FUNCT3_LW = 3'b010;
  localparam [2:0] C_FUNCT3_SW = 3'b110;
  localparam [2:0] C_FUNCT3_ADDI = 3'b000;
  localparam [2:0] C_FUNCT3_JAL = 3'b001;
  localparam [2:0] C_FUNCT3_LI = 3'b010;
  localparam [2:0] C_FUNCT3_LUI_ADDI16SP = 3'b011;
  localparam [2:0] C_FUNCT3_ALU = 3'b100;
  localparam [2:0] C_FUNCT3_J = 3'b101;
  localparam [2:0] C_FUNCT3_BEQZ = 3'b110;
  localparam [2:0] C_FUNCT3_BNEZ = 3'b111;
  localparam [2:0] C_FUNCT3_SLLI = 3'b000;
  localparam [2:0] C_FUNCT3_LWSP = 3'b010;
  localparam [2:0] C_FUNCT3_JR_MV_ADD = 3'b100;
  localparam [2:0] C_FUNCT3_SWSP = 3'b110;

  // The compressed ALU group uses [11:10], then [6:5] for register operations.
  localparam [1:0] C_ALU_SRLI = 2'b00;
  localparam [1:0] C_ALU_SRAI = 2'b01;
  localparam [1:0] C_ALU_ANDI = 2'b10;
  localparam [1:0] C_ALU_REGISTER = 2'b11;
  localparam [1:0] C_ALU_SUB = 2'b00;
  localparam [1:0] C_ALU_XOR = 2'b01;
  localparam [1:0] C_ALU_OR = 2'b10;
  localparam [1:0] C_ALU_AND = 2'b11;

  localparam [4:0] REG_ZERO = 5'd0;
  localparam [4:0] REG_RA = 5'd1;
  localparam [4:0] REG_SP = 5'd2;
  localparam [2:0] FUNCT3_LW = 3'b010;
  localparam [2:0] FUNCT3_JALR = 3'b000;
  localparam [31:0] ILLEGAL_INSTRUCTION = 32'h00000000;
  localparam [31:0] EBREAK_INSTRUCTION = 32'h00100073;

  // Compressed register fields marked with a prime address x8-x15.
  wire [15:0] c = instruction[15:0];
  wire [ 4:0] rd = c[11:7];
  wire [ 4:0] rs2 = c[6:2];
  wire [ 4:0] rdp = {2'b01, c[4:2]};
  wire [ 4:0] rs1p = {2'b01, c[9:7]};
  wire [ 4:0] rs2p = {2'b01, c[4:2]};

  // Rearrange and extend compressed immediates into their RV32I widths.
  // Jump and branch offsets omit bit 0, which is implicitly zero.
  wire [11:0] ci = {{6{c[12]}}, c[12], c[6:2]};
  wire [11:0] lw_offset = {5'b0, c[5], c[12:10], c[6], 2'b00};
  wire [11:0] addi4spn = {2'b00, c[10:7], c[12:11], c[5], c[6], 2'b00};
  wire [11:0] addi16sp = {{2{c[12]}}, c[12], c[4:3], c[5], c[2], c[6], 4'b0000};
  wire [11:0] lwsp_offset = {4'b0000, c[3:2], c[12], c[6:4], 2'b00};
  wire [11:0] swsp_offset = {4'b0000, c[8:7], c[12:9], 2'b00};
  wire [20:1] jump_offset = {{9{c[12]}}, c[12], c[8], c[10:9], c[6], c[7], c[2], c[11], c[5:3]};
  wire [12:1] branch_offset = {{4{c[12]}}, c[12], c[6:5], c[2], c[11:10], c[4:3]};

  // Assemble the base I-type encoding and the S-type word-store encoding.
  function [31:0] encode_i;
    input [11:0] imm;
    input [4:0] src;
    input [2:0] funct3;
    input [4:0] dst;
    input [6:0] opcode;
    begin
      encode_i = {imm, src, funct3, dst, opcode};
    end
  endfunction

  function [31:0] encode_s;
    input [11:0] imm;
    input [4:0] src2;
    input [4:0] src1;
    begin
      encode_s = {imm[11:5], src2, src1, `RISCV_FUNCT3_SW, imm[4:0], `RISCV_OPCODE_STORE};
    end
  endfunction

  always @* begin
    // Unsupported or reserved encodings remain illegal; valid hints expand to
    // their harmless base instruction. Non-compressed words pass through.
    decompressed = ILLEGAL_INSTRUCTION;
    case (c[1:0])
      // Quadrant 0: stack-relative address generation and compact loads/stores.
      C_QUADRANT_0:
      case (c[15:13])
        C_FUNCT3_ADDI4SPN:
        if (addi4spn != 0) decompressed = encode_i(addi4spn, REG_SP, `RISCV_FUNCT3_ADDI, rdp, `RISCV_OPCODE_OP_IMM);
        C_FUNCT3_LW: decompressed = encode_i(lw_offset, rs1p, FUNCT3_LW, rdp, `RISCV_OPCODE_LOAD);
        C_FUNCT3_SW: decompressed = encode_s(lw_offset, rs2p, rs1p);
        default: begin
        end
      endcase
      // Quadrant 1: immediate arithmetic, compact ALU operations and control flow.
      C_QUADRANT_1:
      case (c[15:13])
        C_FUNCT3_ADDI: decompressed = encode_i(ci, rd, `RISCV_FUNCT3_ADDI, rd, `RISCV_OPCODE_OP_IMM);
        C_FUNCT3_JAL, C_FUNCT3_J:
        decompressed = {
          jump_offset[20],
          jump_offset[10:1],
          jump_offset[11],
          jump_offset[19:12],
          (c[15:13] == C_FUNCT3_JAL ? REG_RA : REG_ZERO),
          `RISCV_OPCODE_JAL
        };
        C_FUNCT3_LI: decompressed = encode_i(ci, REG_ZERO, `RISCV_FUNCT3_ADDI, rd, `RISCV_OPCODE_OP_IMM);
        C_FUNCT3_LUI_ADDI16SP: begin
          // The destination selects ADDI16SP instead of LUI when it is x2.
          if (rd == REG_SP) begin
            if (addi16sp != 0)
              decompressed = encode_i(addi16sp, REG_SP, `RISCV_FUNCT3_ADDI, REG_SP, `RISCV_OPCODE_OP_IMM);
          end
          else if (c[12] || c[6:2] != 0) decompressed = {{15{c[12]}}, c[6:2], rd, `RISCV_OPCODE_LUI};
        end
        C_FUNCT3_ALU:
        case (c[11:10])
          // RV32 reserves shift encodings with the high shift bit set.
          C_ALU_SRLI:
          if (!c[12])
            decompressed = encode_i({`RISCV_FUNCT7_SRLI, c[6:2]}, rs1p, `RISCV_FUNCT3_SRLI, rs1p, `RISCV_OPCODE_OP_IMM);
          C_ALU_SRAI:
          if (!c[12])
            decompressed = encode_i({`RISCV_FUNCT7_SRAI, c[6:2]}, rs1p, `RISCV_FUNCT3_SRAI, rs1p, `RISCV_OPCODE_OP_IMM);
          C_ALU_ANDI: decompressed = encode_i(ci, rs1p, `RISCV_FUNCT3_ANDI, rs1p, `RISCV_OPCODE_OP_IMM);
          C_ALU_REGISTER:
          if (!c[12]) begin
            case (c[6:5])
              C_ALU_SUB: decompressed = {`RISCV_FUNCT7_SUB, rs2p, rs1p, `RISCV_FUNCT3_SUB, rs1p, `RISCV_OPCODE_OP};
              C_ALU_XOR: decompressed = {`RISCV_FUNCT7_XOR, rs2p, rs1p, `RISCV_FUNCT3_XOR, rs1p, `RISCV_OPCODE_OP};
              C_ALU_OR:  decompressed = {`RISCV_FUNCT7_OR, rs2p, rs1p, `RISCV_FUNCT3_OR, rs1p, `RISCV_OPCODE_OP};
              C_ALU_AND: decompressed = {`RISCV_FUNCT7_AND, rs2p, rs1p, `RISCV_FUNCT3_AND, rs1p, `RISCV_OPCODE_OP};
            endcase
          end
        endcase
        C_FUNCT3_BEQZ, C_FUNCT3_BNEZ:
        decompressed = {
          branch_offset[12],
          branch_offset[10:5],
          REG_ZERO,
          rs1p,
          (c[13] ? `RISCV_FUNCT3_BNE : `RISCV_FUNCT3_BEQ),
          branch_offset[4:1],
          branch_offset[11],
          `RISCV_OPCODE_BRANCH
        };
        default: begin
        end
      endcase
      // Quadrant 2: stack loads/stores, shifts, register jumps and arithmetic.
      C_QUADRANT_2:
      case (c[15:13])
        C_FUNCT3_SLLI:
        if (!c[12])
          decompressed = encode_i({`RISCV_FUNCT7_SLLI, c[6:2]}, rd, `RISCV_FUNCT3_SLLI, rd, `RISCV_OPCODE_OP_IMM);
        C_FUNCT3_LWSP:
        if (rd != REG_ZERO) decompressed = encode_i(lwsp_offset, REG_SP, FUNCT3_LW, rd, `RISCV_OPCODE_LOAD);
        C_FUNCT3_JR_MV_ADD: begin
          // Bit 12 and zero register fields distinguish JR, MV, EBREAK, JALR and ADD.
          if (!c[12] && rs2 == REG_ZERO && rd != REG_ZERO)
            decompressed = encode_i(12'b0, rd, FUNCT3_JALR, REG_ZERO, `RISCV_OPCODE_JALR);
          else if (!c[12] && rs2 != REG_ZERO)
            decompressed = {`RISCV_FUNCT7_ADD, rs2, REG_ZERO, `RISCV_FUNCT3_ADD, rd, `RISCV_OPCODE_OP};
          else if (c[12] && rs2 == REG_ZERO && rd == REG_ZERO) decompressed = EBREAK_INSTRUCTION;
          else if (c[12] && rs2 == REG_ZERO)
            decompressed = encode_i(12'b0, rd, FUNCT3_JALR, REG_RA, `RISCV_OPCODE_JALR);
          else if (c[12]) decompressed = {`RISCV_FUNCT7_ADD, rs2, rd, `RISCV_FUNCT3_ADD, rd, `RISCV_OPCODE_OP};
        end
        C_FUNCT3_SWSP: decompressed = encode_s(swsp_offset, rs2, REG_SP);
        default: begin
        end
      endcase
      UNCOMPRESSED: decompressed = instruction;
    endcase
  end

endmodule
