// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

// RVX Bootloader Read-Only Memory (ROM) Module
module rvx_bootloader_rom #(

    // Size of the memory in bytes
    parameter SIZE_IN_BYTES = 512

) (

    // Global signals
    input wire clock,
    input wire reset_n,

    // Read-only port
    input  wire [31:0] address,
    output reg  [31:0] rdata,
    input  wire        rrequest,
    output reg         rresponse,
    output reg         rerror

);

  reg  [31:0] rom               [0:SIZE_IN_BYTES/4-1];

  // verilator lint_off UNUSEDSIGNAL
  wire [31:0] effective_address;
  // verilator lint_on UNUSEDSIGNAL

  wire        invalid_address;

  assign invalid_address = $unsigned(address) >= $unsigned(SIZE_IN_BYTES);

  integer i;
  initial begin
    for (i = 0; i < SIZE_IN_BYTES / 4; i = i + 1) rom[i] = 32'h00000000;
    // Bootloader program (compiled from bootloader/rvx_bootloader.c)
    rom[0]  = 32'h400037B7;
    rom[1]  = 32'h00300713;
    rom[2]  = 32'h0007A223;
    rom[3]  = 32'h00E7A623;
    rom[4]  = 32'h01478713;
    rom[5]  = 32'h00072783;
    rom[6]  = 32'h0017F793;
    rom[7]  = 32'hFE079CE3;
    rom[8]  = 32'h400037B7;
    rom[9]  = 32'h0107A703;
    rom[10] = 32'h400036B7;
    rom[11] = 32'h40003637;
    rom[12] = 32'h01078793;
    rom[13] = 32'h00300713;
    rom[14] = 32'h00C68693;
    rom[15] = 32'h01460613;
    rom[16] = 32'h0006A023;
    rom[17] = 32'h00062583;
    rom[18] = 32'h0015F593;
    rom[19] = 32'hFE059CE3;
    rom[20] = 32'h0007A583;
    rom[21] = 32'hFFF70713;
    rom[22] = 32'hFE0714E3;
    rom[23] = 32'h00000097;
    rom[24] = 32'h0A4080E7;
    rom[25] = 32'h525667B7;
    rom[26] = 32'h83078793;
    rom[27] = 32'h00001737;
    rom[28] = 32'h00F50E63;
    rom[29] = 32'h400036B7;
    rom[30] = 32'h00100613;
    rom[31] = 32'h00C6A223;
    rom[32] = 32'h00072703;
    rom[33] = 32'h04F70A63;
    rom[34] = 32'h7790006F;
    rom[35] = 32'h00A72023;
    rom[36] = 32'h00000097;
    rom[37] = 32'h070080E7;
    rom[38] = 32'h000017B7;
    rom[39] = 32'h00A7A223;
    rom[40] = 32'h00000097;
    rom[41] = 32'h060080E7;
    rom[42] = 32'h000017B7;
    rom[43] = 32'h00A7A423;
    rom[44] = 32'h00050493;
    rom[45] = 32'h00000097;
    rom[46] = 32'h04C080E7;
    rom[47] = 32'h000017B7;
    rom[48] = 32'h00A7A623;
    rom[49] = 32'h01000413;
    rom[50] = 32'h00946E63;
    rom[51] = 32'h400037B7;
    rom[52] = 32'h00100713;
    rom[53] = 32'h00E7A223;
    rom[54] = 32'h000017B7;
    rom[55] = 32'h0047A783;
    rom[56] = 32'h00078067;
    rom[57] = 32'h00000097;
    rom[58] = 32'h01C080E7;
    rom[59] = 32'h000017B7;
    rom[60] = 32'h00F407B3;
    rom[61] = 32'h00A7A023;
    rom[62] = 32'h00440413;
    rom[63] = 32'hFCDFF06F;
    rom[64] = 32'h40003637;
    rom[65] = 32'h400035B7;
    rom[66] = 32'h400036B7;
    rom[67] = 32'h00000713;
    rom[68] = 32'h00000513;
    rom[69] = 32'h00C60613;
    rom[70] = 32'h01458593;
    rom[71] = 32'h01068693;
    rom[72] = 32'h02000313;
    rom[73] = 32'h00062023;
    rom[74] = 32'h0005A783;
    rom[75] = 32'h0017F793;
    rom[76] = 32'hFE079CE3;
    rom[77] = 32'h0006A783;
    rom[78] = 32'h0FF7F793;
    rom[79] = 32'h00E797B3;
    rom[80] = 32'h00870713;
    rom[81] = 32'h00F56533;
    rom[82] = 32'hFC671EE3;
    rom[83] = 32'h00008067;
  end

  assign effective_address = $unsigned(address[31:0] >> 2);

  always @(posedge clock) begin
    if (!reset_n | invalid_address) rdata <= 32'h00000000;
    else rdata <= rom[effective_address];
  end

  always @(posedge clock) begin
    rresponse <= reset_n && rrequest;
    rerror <= reset_n && rrequest && invalid_address;
  end

endmodule
