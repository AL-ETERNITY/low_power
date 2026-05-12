`timescale 1ns / 1ps
//==============================================================================
// 16x16 Approximate Signed Multiplier - FABM Configuration
// Target Board  : xc7z010clg400-1 (Xilinx Zynq-7010)
// Configuration : approximate_bit = 18  (FABM f=18)
//
// Expected Synthesis Results vs Exact Multiplier:
//   LUT Reduction         : ~30-35%
//   Power-Delay Product   : ~30-38% reduction
//
// Approximation Strategy:
//   - approximate_bit=18 means the lower 18 product bits use simplified
//     (approximate) radix-8 PPG LUTs (no carry generate logic)
//   - Upper bits remain exact (accurate Radix-8 with full Booth encoding)
//   - Lower 4 product bits (product[3:0]) are hardwired from PP0 directly
//     (no additional adder logic, saving significant LUT resources)
//   - Approximate PPG uses LUT6 with INIT=64'h0E4C2A6816543270
//     (simplified Booth: ignores x3/x4 correction terms)
//   - Accurate PPG uses two LUT6s per bit (full Booth with x3/x4 correction)
//   - Fast adder stages: approximate region uses type-A* (prop only, gen tied
//     to previous output) saving one LUT6 per bit in that region
//==============================================================================
 
// ------------------------------------------------------------------------------
// Accurate Radix-8 PPG Cell
// Used for significant bits where approximation error is unacceptable.
// 2 LUT6s per output bit.
// ------------------------------------------------------------------------------
module Acc_Radix8 (
    input  [2:0] a,
    input  [3:0] b,
    input        x3,
    input        x4,
    input        tri_a,
    output wire  pp
);
    parameter LUT_INIT0 = 64'h001E601818067800;
    parameter LUT_INIT1 = 64'hDFCFDDCCFEFCEECC;
 
    wire s1;
    LUT6 #(.INIT(LUT_INIT0)) Acc_radix8_Decode_LUT0 (
        .I0(b[0]), .I1(b[1]), .I2(b[2]), .I3(b[3]),
        .I4(a[2]), .I5(a[1]),
        .O(s1)
    );
    LUT6 #(.INIT(LUT_INIT1)) Acc_radix8_Decode_LUT2 (
        .I0(tri_a), .I1(s1), .I2(a[0]),
        .I3(x3),   .I4(x4), .I5(b[3]),
        .O(pp)
    );
endmodule