// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

`include "rvx_constants.vh"

module rvx_core_trap (

    input wire ecall_s1,
    input wire ebreak_s1,
    input wire global_interrupt_enable_s1,
    input wire illegal_instruction_s1,
    input wire instruction_access_fault_s1,
    input wire interrupt_pending_s1,
    input wire misaligned_instruction_address_s1,
    input wire misaligned_load_s1,
    input wire misaligned_store_s1,
    input wire load_access_fault_s2,
    input wire store_access_fault_s2,

    output wire take_trap_s1

);

  // Access faults in stage 2 belong to the older instruction and also squash the instruction in stage 1
  wire exception_pending = illegal_instruction_s1 | misaligned_load_s1 | misaligned_store_s1 |
      misaligned_instruction_address_s1 | ecall_s1 | ebreak_s1 | instruction_access_fault_s1 | load_access_fault_s2 |
      store_access_fault_s2;

  assign take_trap_s1 = (global_interrupt_enable_s1 & interrupt_pending_s1) | exception_pending;

endmodule
