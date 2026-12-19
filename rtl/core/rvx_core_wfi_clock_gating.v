// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

module rvx_core_wfi_clock_gating (

    input wire clock,
    input wire reset_n,
    input wire wfi_s1,
    input wire irq,

    output wire clock_gated

);

  reg clock_disable_latch;

  always @(wfi_s1, irq, reset_n) begin
    if (!reset_n) begin
      clock_disable_latch <= 1'b0;
    end else begin
      if (wfi_s1)
        clock_disable_latch <= 1'b1;
      else if (irq)
        clock_disable_latch <= 1'b0;
    end
  end

  assign clock_gated = clock & !clock_disable_latch;

endmodule
