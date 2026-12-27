// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

`include "rvx_test_macros.vh"

module rvx_core_decompressor_tb ();

  reg [31:0] instruction;
  wire [31:0] decompressed;
  integer error_count;

  rvx_core_decompressor rvx_core_decompressor_instance (
      .instruction (instruction),
      .decompressed(decompressed)
  );

  task check_instruction;
    input [255:0] description;
    input [31:0] encoded;
    input [31:0] expected;
    begin
      instruction = encoded;
      #1;
      $display("");
      $display("Testing %0s...", description);
      $display("----------------------------------------");
      if (decompressed !== expected)
        $display("Instruction: %08x, expected: %08x, actual: %08x", encoded, expected, decompressed);
      `RVX_ASSERT(decompressed === expected, "Unexpected decompressed instruction.")
    end
  endtask

  initial begin
    error_count = 0;
    instruction = 32'b0;

    // Encodings and expansions were assembled independently with GNU as.
    check_instruction("c.addi4spn", 32'h00001fe0, 32'h3fc10413);
    check_instruction("c.lw",       32'h00005f7c, 32'h07c72783);
    check_instruction("c.sw",       32'h0000df7c, 32'h06f72e23);
    check_instruction("c.addi",     32'h00001501, 32'hfe050513);
    check_instruction("c.jal +2046", 32'h00002ffd, 32'h7fe000ef);
    check_instruction("c.jal -2048", 32'h00003001, 32'h801ff0ef);
    check_instruction("c.li",       32'h00005581, 32'hfe000593);
    check_instruction("c.addi16sp -512", 32'h00007101, 32'he0010113);
    check_instruction("c.addi16sp +496", 32'h0000617d, 32'h1f010113);
    check_instruction("c.lui negative", 32'h00007601, 32'hfffe0637);
    check_instruction("c.lui positive", 32'h0000667d, 32'h0001f637);
    check_instruction("c.srli",     32'h000082fd, 32'h01f6d693);
    check_instruction("c.srai",     32'h000086fd, 32'h41f6d693);
    check_instruction("c.andi",     32'h00009a81, 32'hfe06f693);
    check_instruction("c.sub",      32'h00008e99, 32'h40e686b3);
    check_instruction("c.xor",      32'h00008eb9, 32'h00e6c6b3);
    check_instruction("c.or",       32'h00008ed9, 32'h00e6e6b3);
    check_instruction("c.and",      32'h00008ef9, 32'h00e6f6b3);
    check_instruction("c.j -2048",  32'h0000b001, 32'h801ff06f);
    check_instruction("c.j +2046",  32'h0000affd, 32'h7fe0006f);
    check_instruction("c.beqz +254", 32'h0000cefd, 32'h0e068f63);
    check_instruction("c.beqz -256", 32'h0000d281, 32'hf00680e3);
    check_instruction("c.bnez -256", 32'h0000f281, 32'hf00690e3);
    check_instruction("c.bnez +254", 32'h0000eefd, 32'h0e069f63);
    check_instruction("c.slli",     32'h0000057e, 32'h01f51513);
    check_instruction("c.lwsp",     32'h0000557e, 32'h0fc12503);
    check_instruction("c.jr",       32'h00008502, 32'h00050067);
    check_instruction("c.mv",       32'h0000852e, 32'h00b00533);
    check_instruction("c.ebreak",   32'h00009002, 32'h00100073);
    check_instruction("c.jalr",     32'h00009502, 32'h000500e7);
    check_instruction("c.add",      32'h0000952e, 32'h00b50533);
    check_instruction("c.swsp",     32'h0000dfae, 32'h0eb12e23);

    check_instruction("c.addi4spn mixed", 32'h00001444, 32'h22410493);
    check_instruction("c.lw mixed",       32'h0000416c, 32'h04452583);
    check_instruction("c.sw mixed",       32'h0000c16c, 32'h04b52223);
    check_instruction("c.addi16sp mixed", 32'h00007171, 32'hf5010113);
    check_instruction("c.jal mixed",      32'h00002b1d, 32'h536000ef);
    check_instruction("c.j mixed",        32'h0000be99, 32'hb57ff06f);
    check_instruction("c.beqz mixed",     32'h0000cd29, 32'h04050d63);
    check_instruction("c.bnez mixed",     32'h0000fd29, 32'hf4051de3);
    check_instruction("c.lwsp mixed",     32'h000045ba, 32'h08c12583);
    check_instruction("c.swsp mixed",     32'h0000cb2e, 32'h08b12a23);

    check_instruction("upper halfword ignored", 32'ha5a51501, 32'hfe050513);
    check_instruction("32-bit passthrough", 32'hfedcba93, 32'hfedcba93);
    check_instruction("32-bit ebreak", 32'h00100073, 32'h00100073);

    check_instruction("c.nop",         32'h00000001, 32'h00000013);
    check_instruction("c.addi hint",   32'h00000005, 32'h00100013);
    check_instruction("c.li hint",     32'h00005001, 32'hfe000013);
    check_instruction("c.lui hint",    32'h00006005, 32'h00001037);
    check_instruction("c.slli hint",   32'h00000006, 32'h00101013);
    check_instruction("c.mv hint",     32'h0000802e, 32'h00b00033);
    check_instruction("c.add hint",    32'h0000902e, 32'h00b00033);

    check_instruction("zero encoding",     32'h00000000, 32'h00000000);
    check_instruction("c.addi16sp zero",   32'h00006101, 32'h00000000);
    check_instruction("c.lui zero",        32'h00006601, 32'h00000000);
    check_instruction("c.lwsp x0",         32'h00004002, 32'h00000000);
    check_instruction("c.jr x0",           32'h00008002, 32'h00000000);
    check_instruction("c.srli RV64 shift", 32'h000092fd, 32'h00000000);
    check_instruction("c.srai RV64 shift", 32'h000096fd, 32'h00000000);
    check_instruction("c.slli RV64 shift", 32'h0000157e, 32'h00000000);
    check_instruction("RV64 c.subw",       32'h00009e99, 32'h00000000);
    check_instruction("unsupported c.fld", 32'h00002000, 32'h00000000);
    check_instruction("unsupported c.flw", 32'h00006000, 32'h00000000);
    check_instruction("unsupported c.fsw", 32'h0000e000, 32'h00000000);

    $display("");
    $display("Testbench result:");
    $display("-----------------");
    $display("");
    if (error_count === 0) $display("Passed RTL testbench for the RVX core decompressor.");
    else $display("[ERROR] RVX core decompressor failed one or more unit tests.");
    $display("");

    $finish();
  end

endmodule
