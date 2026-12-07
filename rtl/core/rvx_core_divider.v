// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

module rvx_core_divider (

    input wire clock,
    input wire reset_n,

    input wire        start_s2,
    input wire        consume_s2,
    input wire [ 1:0] operation_s2,
    input wire [31:0] dividend_s2,
    input wire [31:0] divisor_s2,

    output reg        busy_s2,
    output reg        result_valid_s2,
    output reg [31:0] result_s2

);

  reg  [31:0] quotient;
  reg  [31:0] remainder;
  reg  [31:0] divisor_magnitude;
  reg  [ 5:0] iterations_remaining;
  reg         negate_quotient;
  reg         negate_remainder;
  reg         select_remainder;

  // DIV/DIVU and REM/REMU share the same iterative datapath.
  wire        signed_operation = !operation_s2[0];
  wire        operation_returns_remainder = operation_s2[1];
  wire        dividend_negative = signed_operation && dividend_s2[31];
  wire        divisor_negative = signed_operation && divisor_s2[31];

  // Restoring-division step: shift in the next dividend bit, subtract when
  // the partial remainder is large enough, and append that decision to the quotient.
  wire [32:0] trial_remainder = {remainder, quotient[31]};
  wire        subtract_divisor = trial_remainder >= {1'b0, divisor_magnitude};
  wire [31:0] reduced_remainder = subtract_divisor ? trial_remainder[31:0] - divisor_magnitude : trial_remainder[31:0];
  wire [31:0] next_quotient = {quotient[30:0], subtract_divisor};

  always @(posedge clock) begin
    if (!reset_n) begin
      busy_s2              <= 1'b0;
      result_valid_s2      <= 1'b0;
      result_s2            <= 32'b0;
      quotient             <= 32'b0;
      remainder            <= 32'b0;
      divisor_magnitude    <= 32'b0;
      iterations_remaining <= 6'b0;
      negate_quotient      <= 1'b0;
      negate_remainder     <= 1'b0;
      select_remainder     <= 1'b0;
    end
    else if (start_s2 && !busy_s2 && !result_valid_s2) begin
      // RISC-V defines divide-by-zero as an all-ones quotient and the original dividend as the remainder.
      if (divisor_s2 == 32'b0) begin
        result_s2       <= operation_returns_remainder ? dividend_s2 : 32'hffffffff;
        result_valid_s2 <= 1'b1;
      end
      else begin
        // Convert signed operands to magnitudes; correct signs after all 32 quotient bits are generated.
        quotient             <= dividend_negative ? -dividend_s2 : dividend_s2;
        divisor_magnitude    <= divisor_negative ? -divisor_s2 : divisor_s2;
        remainder            <= 32'b0;
        iterations_remaining <= 6'd32;
        negate_quotient      <= dividend_negative ^ divisor_negative;
        negate_remainder     <= dividend_negative;
        select_remainder     <= operation_returns_remainder;
        busy_s2              <= 1'b1;
      end
    end
    else if (busy_s2) begin
      // Perform one restoring-division step per cycle.
      quotient             <= next_quotient;
      remainder            <= reduced_remainder;
      iterations_remaining <= iterations_remaining - 1'b1;
      if (iterations_remaining == 6'd1) begin
        busy_s2         <= 1'b0;
        result_valid_s2 <= 1'b1;
        if (select_remainder) begin
          result_s2 <= negate_remainder ? -reduced_remainder : reduced_remainder;
        end
        else begin
          result_s2 <= negate_quotient ? -next_quotient : next_quotient;
        end
      end
    end
    else if (consume_s2) result_valid_s2 <= 1'b0;
  end

endmodule
