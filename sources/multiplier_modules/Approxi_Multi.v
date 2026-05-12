// ==============================================================================
// Main Approximate Multiplier Module
// approximate_bit = 18 → FABM configuration
//
// Partial Product Overview (Radix-8 Booth, 5 PPs for 16-bit input):
//   PP0 : Radix-16 (bits b[3:1]), 22 bits wide  → bits [3:0] go direct to output
//   PP1 : Radix-8  (bits b[6:4]), 20 bits wide  → shifted by 4
//   PP2 : Radix-8  (bits b[9:7]), 20 bits wide  → shifted by 7
//   PP3 : Radix-8  (bits b[12:10]), 20 bits wide → shifted by 10
//   PP4 : Radix-8  (bits b[15:13]), 19 bits wide → shifted by 13
//
// With approximate_bit=18:
//   PP1[0..13] → approximate (LUT_INIT=64'h0E4C2A6816543270)
//   PP2[0..10] → approximate
//   PP3[0..7]  → approximate
//   PP4[0..4]  → approximate
//   All remaining → accurate (Acc_Radix8)
//
// Fast adder type-A* region (bits 8..17) uses XOR-only propagate,
// gen tied to PP0[i-1], eliminating one LUT6 per bit = ~10 fewer LUTs.
// ==============================================================================
module Approxi_Multi #(parameter approximate_bit = 10'd14)(
    input  wire [15:0] a,
    input  wire [15:0] b,
    output wire [31:0] product
);
 
    wire [21:0] PP0;
    wire [19:0] PP1;
    wire [19:0] PP2;
    wire [19:0] PP3;
    wire [18:0] PP4;
 
    // mult_a = 4*a (sign-extended) used in Booth encoding
    wire [18:0] mult_a;
    assign mult_a = {a[15], a[15:0], 2'b0};
 
    //--------------------------------------------------------------------------
    // 3*A generation
    //--------------------------------------------------------------------------
    wire [16:0] tri_a;
    Triple_A_Generation Tri_a (
        .a(a[15:0]),
        .tri_a(tri_a)
    );
 
    //--------------------------------------------------------------------------
    // PP0 - Approximate Radix-16 Partial Product Generation
    // LUT_INIT = 64'h0E4C2A6816543270 encodes the simplified radix-16 table
    // Bit 0 is a special case (no upper inputs)
    //--------------------------------------------------------------------------
    LUT6 #(.INIT(64'h0E4C2A6816543270)) App_radix16_inst0 (
        .I0(b[1]), .I1(b[2]), .I2(b[3]),
        .I3(1'b0), .I4(1'b0), .I5(1'b0),
        .O(PP0[0])
    );
 
    genvar i;
    generate
        for (i = 1; i < 18; i = i+1) begin : pp0_gen
            LUT6 #(.INIT(64'h0E4C2A6816543270)) App_radix16_inst (
                .I0(b[1]),        .I1(b[2]),        .I2(b[3]),
                .I3(mult_a[i+1]), .I4(mult_a[i]),   .I5(tri_a[i-1]),
                .O(PP0[i])
            );
        end
    endgenerate
 
    //--------------------------------------------------------------------------
    // Radix-8 Selection Signals x3, x4 for accurate PPG cells
    // One LUT6_2 per encoding group - each covers one radix-8 digit of b
    //--------------------------------------------------------------------------
    wire [4:1] x3, x4;
 
    LUT6_2 #(.INIT(64'h0180018006600660)) radix8_encode1 (
        .I0(b[3]),  .I1(b[4]),  .I2(b[5]),  .I3(b[6]),
        .I4(1'b1),  .I5(1'b1),
        .O6(x4[1]), .O5(x3[1])
    );
    LUT6_2 #(.INIT(64'h0180018006600660)) radix8_encode2 (
        .I0(b[6]),  .I1(b[7]),  .I2(b[8]),  .I3(b[9]),
        .I4(1'b1),  .I5(1'b1),
        .O6(x4[2]), .O5(x3[2])
    );
    LUT6_2 #(.INIT(64'h0180018006600660)) radix8_encode3 (
        .I0(b[9]),  .I1(b[10]), .I2(b[11]), .I3(b[12]),
        .I4(1'b1),  .I5(1'b1),
        .O6(x4[3]), .O5(x3[3])
    );
    LUT6_2 #(.INIT(64'h0180018006600660)) radix8_encode4 (
        .I0(b[12]), .I1(b[13]), .I2(b[14]), .I3(b[15]),
        .I4(1'b1),  .I5(1'b1),
        .O6(x4[4]), .O5(x3[4])
    );
 
    //--------------------------------------------------------------------------
    // PP1 - Radix-8 PPG (b[6:4] digit)
    // approximate_bit=18 → bits [0..13] approximate, [14..16] accurate
    //--------------------------------------------------------------------------
    generate
        // Approximate bits for PP1 (approximate_bit=18 → 18-4=14 approx bits)
        for (i = 0; (i < approximate_bit - 4) && (approximate_bit < 21 && approximate_bit > 4); i = i+1) begin : pp1_app
            LUT6 #(.INIT(64'h0E4C2A6816543270)) App_radix8_inst1 (
                .I0(b[4]),        .I1(b[5]),        .I2(b[6]),
                .I3(mult_a[i+2]), .I4(mult_a[i+1]), .I5(tri_a[i]),
                .O(PP1[i])
            );
        end
        // Accurate bits for PP1
        for (i = approximate_bit - 4; (i < 17) && (approximate_bit < 21 && approximate_bit > 4); i = i+1) begin : pp1_acc
            Acc_Radix8 Radix8_inst1 (
                .a(mult_a[i+2:i]), .b(b[6:3]),
                .tri_a(tri_a[i]),
                .x3(x3[1]), .x4(x4[1]),
                .pp(PP1[i])
            );
        end
        // All accurate when approximate_bit <= 4
        for (i = 0; (i < 17) && (approximate_bit <= 4); i = i+1) begin : pp1_acc_all
            Acc_Radix8 Radix8_inst1 (
                .a(mult_a[i+2:i]), .b(b[6:3]),
                .tri_a(tri_a[i]),
                .x3(x3[1]), .x4(x4[1]),
                .pp(PP1[i])
            );
        end
        // All approximate when approximate_bit >= 21
        for (i = 0; (i < 17) && (approximate_bit >= 21); i = i+1) begin : pp1_app_all
            LUT6 #(.INIT(64'h0E4C2A6816543270)) App_radix8_inst1 (
                .I0(b[4]),        .I1(b[5]),        .I2(b[6]),
                .I3(mult_a[i+2]), .I4(mult_a[i+1]), .I5(tri_a[i]),
                .O(PP1[i])
            );
        end
    endgenerate
 
    //--------------------------------------------------------------------------
    // PP2 - Radix-8 PPG (b[9:7] digit)
    // approximate_bit=18 → bits [0..10] approximate, [11..16] accurate
    //--------------------------------------------------------------------------
    generate
        for (i = 0; (i < approximate_bit - 7) && (approximate_bit < 24 && approximate_bit > 7); i = i+1) begin : pp2_app
            LUT6 #(.INIT(64'h0E4C2A6816543270)) App_radix8_inst2 (
                .I0(b[7]),        .I1(b[8]),        .I2(b[9]),
                .I3(mult_a[i+2]), .I4(mult_a[i+1]), .I5(tri_a[i]),
                .O(PP2[i])
            );
        end
        for (i = approximate_bit - 7; (i < 17) && (approximate_bit < 24 && approximate_bit > 7); i = i+1) begin : pp2_acc
            Acc_Radix8 Radix8_inst2 (
                .a(mult_a[i+2:i]), .b(b[9:6]),
                .tri_a(tri_a[i]),
                .x3(x3[2]), .x4(x4[2]),
                .pp(PP2[i])
            );
        end
        for (i = 0; (i < 17) && (approximate_bit <= 7); i = i+1) begin : pp2_acc_all
            Acc_Radix8 Radix8_inst2 (
                .a(mult_a[i+2:i]), .b(b[9:6]),
                .tri_a(tri_a[i]),
                .x3(x3[2]), .x4(x4[2]),
                .pp(PP2[i])
            );
        end
        for (i = 0; (i < 17) && (approximate_bit >= 24); i = i+1) begin : pp2_app_all
            LUT6 #(.INIT(64'h0E4C2A6816543270)) App_radix8_inst2 (
                .I0(b[7]),        .I1(b[8]),        .I2(b[9]),
                .I3(mult_a[i+2]), .I4(mult_a[i+1]), .I5(tri_a[i]),
                .O(PP2[i])
            );
        end
    endgenerate
 
    //--------------------------------------------------------------------------
    // PP3 - Radix-8 PPG (b[12:10] digit)
    // approximate_bit=18 → bits [0..7] approximate, [8..16] accurate
    //--------------------------------------------------------------------------
    generate
        for (i = 0; (i < approximate_bit - 10) && (approximate_bit < 27 && approximate_bit > 10); i = i+1) begin : pp3_app
            LUT6 #(.INIT(64'h0E4C2A6816543270)) App_radix8_inst3 (
                .I0(b[10]),       .I1(b[11]),       .I2(b[12]),
                .I3(mult_a[i+2]), .I4(mult_a[i+1]), .I5(tri_a[i]),
                .O(PP3[i])
            );
        end
        for (i = approximate_bit - 10; (i < 17) && (approximate_bit < 27 && approximate_bit > 10); i = i+1) begin : pp3_acc
            Acc_Radix8 Radix8_inst3 (
                .a(mult_a[i+2:i]), .b(b[12:9]),
                .tri_a(tri_a[i]),
                .x3(x3[3]), .x4(x4[3]),
                .pp(PP3[i])
            );
        end
        for (i = 0; (i < 17) && (approximate_bit <= 10); i = i+1) begin : pp3_acc_all
            Acc_Radix8 Radix8_inst3 (
                .a(mult_a[i+2:i]), .b(b[12:9]),
                .tri_a(tri_a[i]),
                .x3(x3[3]), .x4(x4[3]),
                .pp(PP3[i])
            );
        end
        for (i = 0; (i < 17) && (approximate_bit >= 27); i = i+1) begin : pp3_app_all
            LUT6 #(.INIT(64'h0E4C2A6816543270)) App_radix8_inst3 (
                .I0(b[10]),       .I1(b[11]),       .I2(b[12]),
                .I3(mult_a[i+2]), .I4(mult_a[i+1]), .I5(tri_a[i]),
                .O(PP3[i])
            );
        end
    endgenerate
 
    //--------------------------------------------------------------------------
    // PP4 - Radix-8 PPG (b[15:13] digit)
    // approximate_bit=18 → bits [0..4] approximate, [5..16] accurate
    //--------------------------------------------------------------------------
    generate
        for (i = 0; (i < approximate_bit - 13) && (approximate_bit < 30 && approximate_bit > 13); i = i+1) begin : pp4_app
            LUT6 #(.INIT(64'h0E4C2A6816543270)) App_radix8_inst4 (
                .I0(b[13]),       .I1(b[14]),       .I2(b[15]),
                .I3(mult_a[i+2]), .I4(mult_a[i+1]), .I5(tri_a[i]),
                .O(PP4[i])
            );
        end
        for (i = approximate_bit - 13; (i < 17) && (approximate_bit < 30 && approximate_bit > 13); i = i+1) begin : pp4_acc
            Acc_Radix8 Radix8_inst4 (
                .a(mult_a[i+2:i]), .b(b[15:12]),
                .tri_a(tri_a[i]),
                .x3(x3[4]), .x4(x4[4]),
                .pp(PP4[i])
            );
        end
        for (i = 0; (i < 17) && (approximate_bit <= 13); i = i+1) begin : pp4_acc_all
            Acc_Radix8 Radix8_inst4 (
                .a(mult_a[i+2:i]), .b(b[15:12]),
                .tri_a(tri_a[i]),
                .x3(x3[4]), .x4(x4[4]),
                .pp(PP4[i])
            );
        end
        for (i = 0; (i < 17) && (approximate_bit >= 30); i = i+1) begin : pp4_app_all
            LUT6 #(.INIT(64'h0E4C2A6816543270)) App_radix8_inst4 (
                .I0(b[13]),       .I1(b[14]),       .I2(b[15]),
                .I3(mult_a[i+2]), .I4(mult_a[i+1]), .I5(tri_a[i]),
                .O(PP4[i])
            );
        end
    endgenerate
 
    //--------------------------------------------------------------------------
    // Sign bit extension - PP0
    // LUT6_2 merges sign bit and MSB computation saving 1 LUT vs two separate
    //--------------------------------------------------------------------------
    wire sign_bit;
    LUT6_2 #(.INIT(64'hF18FF18F0E700E70)) Sign_LUT0 (
        .I0(b[1]), .I1(b[2]), .I2(b[3]), .I3(a[15]),
        .I4(1'b1), .I5(1'b1),
        .O6(PP0[21]), .O5(sign_bit)
    );
    assign PP0[18] = sign_bit;
    assign PP0[19] = sign_bit;
    assign PP0[20] = sign_bit;
 
    // PP1 sign extension
    LUT6 #(.INIT(64'hFF0180FFFF0180FF)) Sign_LUT1 (
        .I0(b[3]), .I1(b[4]), .I2(b[5]), .I3(b[6]),
        .I4(a[15]), .I5(1'b1),
        .O(PP1[17])
    );
    assign PP1[19:18] = 2'b11;
 
    // PP2 sign extension
    LUT6 #(.INIT(64'hFF0180FFFF0180FF)) LUT_inst22 (
        .I0(b[6]), .I1(b[7]), .I2(b[8]), .I3(b[9]),
        .I4(a[15]), .I5(1'b1),
        .O(PP2[17])
    );
    assign PP2[19:18] = 2'b11;
 
    // PP3 sign extension
    LUT6 #(.INIT(64'hFF0180FFFF0180FF)) Sign_LUT2 (
        .I0(b[9]), .I1(b[10]), .I2(b[11]), .I3(b[12]),
        .I4(a[15]), .I5(1'b1),
        .O(PP3[17])
    );
    assign PP3[19:18] = 2'b11;
 
    // PP4 sign extension
    LUT6 #(.INIT(64'hFF0180FFFF0180FF)) Sign_LUT3 (
        .I0(b[12]), .I1(b[13]), .I2(b[14]), .I3(b[15]),
        .I4(a[15]), .I5(1'b1),
        .O(PP4[17])
    );
    assign PP4[18] = 1'b1;
 
    //==========================================================================
    // Partial Product Accumulation - Step 1
    // Combines PP0, PP1, PP2 using fast carry-save adder logic
    // prop/gen computed via LUT6 and LUT6_2 primitives
    //==========================================================================
    wire [26:4] prop0, gen0;
 
    //--- Bits [4:7] - boundary region depends on approximate_bit ---
    generate
        if (approximate_bit == 4) begin : step1_b4
            LUT6_2 #(.INIT(64'h7887877880080880)) fa1_L4 (
                .I0(1'b0), .I1(1'b0), .I2(1'b0),
                .I3(PP1[0]), .I4(PP0[4]), .I5(1'b1),
                .O6(prop0[4]), .O5(gen0[4])
            );
            LUT6_2 #(.INIT(64'h7887877880080880)) fa1_L5 (
                .I0(PP1[0]), .I1(PP0[4]), .I2(1'b0),
                .I3(PP1[1]), .I4(PP0[5]), .I5(1'b1),
                .O6(prop0[5]), .O5(gen0[5])
            );
            LUT6_2 #(.INIT(64'h7887877880080880)) fa1_L6 (
                .I0(PP1[1]), .I1(PP0[5]), .I2(1'b0),
                .I3(PP1[2]), .I4(PP0[6]), .I5(1'b1),
                .O6(prop0[6]), .O5(gen0[6])
            );
            LUT6_2 #(.INIT(64'h7887877880080880)) fa1_L7 (
                .I0(PP1[2]), .I1(PP0[6]), .I2(PP2[0]),
                .I3(PP1[3]), .I4(PP0[7]), .I5(1'b1),
                .O6(prop0[7]), .O5(gen0[7])
            );
        end
        if (approximate_bit == 5) begin : step1_b5
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa1_L4 (
                .I0(1'b0), .I1(1'b0), .I2(1'b0), .I3(1'b0),
                .I4(PP1[0]), .I5(PP0[4]),
                .O(prop0[4])
            );
            assign gen0[4] = 1'b0;
            LUT6_2 #(.INIT(64'h7887877880080880)) fa1_L5 (
                .I0(PP1[0]), .I1(PP0[4]), .I2(1'b0),
                .I3(PP1[1]), .I4(PP0[5]), .I5(1'b1),
                .O6(prop0[5]), .O5(gen0[5])
            );
            LUT6_2 #(.INIT(64'h7887877880080880)) fa1_L6 (
                .I0(PP1[1]), .I1(PP0[5]), .I2(1'b0),
                .I3(PP1[2]), .I4(PP0[6]), .I5(1'b1),
                .O6(prop0[6]), .O5(gen0[6])
            );
            LUT6_2 #(.INIT(64'h7887877880080880)) fa1_L7 (
                .I0(PP1[2]), .I1(PP0[6]), .I2(PP2[0]),
                .I3(PP1[3]), .I4(PP0[7]), .I5(1'b1),
                .O6(prop0[7]), .O5(gen0[7])
            );
        end
        if (approximate_bit == 6) begin : step1_b6
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa1_L4 (
                .I0(1'b0), .I1(1'b0), .I2(1'b0), .I3(1'b0),
                .I4(PP1[0]), .I5(PP0[4]),
                .O(prop0[4])
            );
            assign gen0[4] = 1'b0;
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa1_L5 (
                .I0(1'b0), .I1(PP1[0]), .I2(PP0[4]), .I3(1'b0),
                .I4(PP1[1]), .I5(PP0[5]),
                .O(prop0[5])
            );
            assign gen0[5] = PP0[4];
            LUT6_2 #(.INIT(64'h7887877880080880)) fa1_L6 (
                .I0(PP1[1]), .I1(PP0[5]), .I2(1'b0),
                .I3(PP1[2]), .I4(PP0[6]), .I5(1'b1),
                .O6(prop0[6]), .O5(gen0[6])
            );
            LUT6_2 #(.INIT(64'h7887877880080880)) fa1_L7 (
                .I0(PP1[2]), .I1(PP0[6]), .I2(PP2[0]),
                .I3(PP1[3]), .I4(PP0[7]), .I5(1'b1),
                .O6(prop0[7]), .O5(gen0[7])
            );
        end
        if (approximate_bit == 7) begin : step1_b7
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa1_L4 (
                .I0(1'b0), .I1(1'b0), .I2(1'b0), .I3(1'b0),
                .I4(PP1[0]), .I5(PP0[4]),
                .O(prop0[4])
            );
            assign gen0[4] = 1'b0;
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa1_L5 (
                .I0(1'b0), .I1(PP1[0]), .I2(PP0[4]), .I3(1'b0),
                .I4(PP1[1]), .I5(PP0[5]),
                .O(prop0[5])
            );
            assign gen0[5] = PP0[4];
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa1_L6 (
                .I0(1'b0), .I1(PP1[1]), .I2(PP0[5]), .I3(1'b0),
                .I4(PP1[2]), .I5(PP0[6]),
                .O(prop0[6])
            );
            assign gen0[6] = PP0[5];
            LUT6_2 #(.INIT(64'h7887877880080880)) fa1_L7 (
                .I0(PP1[2]), .I1(PP0[6]), .I2(PP2[0]),
                .I3(PP1[3]), .I4(PP0[7]), .I5(1'b1),
                .O6(prop0[7]), .O5(gen0[7])
            );
        end
        if (approximate_bit >= 8) begin : step1_b8
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa1_L4 (
                .I0(1'b0), .I1(1'b0), .I2(1'b0), .I3(1'b0),
                .I4(PP1[0]), .I5(PP0[4]),
                .O(prop0[4])
            );
            assign gen0[4] = 1'b0;
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa1_L5 (
                .I0(1'b0), .I1(PP1[0]), .I2(PP0[4]), .I3(1'b0),
                .I4(PP1[1]), .I5(PP0[5]),
                .O(prop0[5])
            );
            assign gen0[5] = PP0[4];
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa1_L6 (
                .I0(1'b0), .I1(PP1[1]), .I2(PP0[5]), .I3(1'b0),
                .I4(PP1[2]), .I5(PP0[6]),
                .O(prop0[6])
            );
            assign gen0[6] = PP0[5];
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa1_L7 (
                .I0(1'b0), .I1(PP1[2]), .I2(PP0[6]),
                .I3(PP2[0]), .I4(PP1[3]), .I5(PP0[7]),
                .O(prop0[7])
            );
            assign gen0[7] = PP0[6];
        end
    endgenerate
 
    //--- Bits [8..21]: type-A* (approx region) and type-A (accurate region) ---
    generate
        // type-A* - approximate region: prop only, gen = PP0[i-1]
        for (i = 8; (i < approximate_bit) && (approximate_bit > 8) && (approximate_bit < 22); i = i+1) begin : fa1_star
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa1_prop_star (
                .I0(PP2[i-8]), .I1(PP1[i-5]), .I2(PP0[i-1]),
                .I3(PP2[i-7]), .I4(PP1[i-4]), .I5(PP0[i]),
                .O(prop0[i])
            );
            assign gen0[i] = PP0[i-1];
        end
        // type-A - accurate region
        for (i = approximate_bit; (i < 22) && (approximate_bit > 8) && (approximate_bit < 22); i = i+1) begin : fa1_acc
            LUT6 #(.INIT(64'h17E8E817E81717E8)) fa1_prop_acc (
                .I0(PP2[i-8]), .I1(PP1[i-5]), .I2(PP0[i-1]),
                .I3(PP2[i-7]), .I4(PP1[i-4]), .I5(PP0[i]),
                .O(prop0[i])
            );
            LUT6 #(.INIT(64'hE80000E800E8E800)) fa1_gen_acc (
                .I0(PP2[i-8]), .I1(PP1[i-5]), .I2(PP0[i-1]),
                .I3(PP2[i-7]), .I4(PP1[i-4]), .I5(PP0[i]),
                .O(gen0[i])
            );
        end
        // All accurate when approximate_bit <= 8
        for (i = 8; (i < 22) && (approximate_bit <= 8); i = i+1) begin : fa1_all_acc
            LUT6 #(.INIT(64'h17E8E817E81717E8)) fa1_prop_acc2 (
                .I0(PP2[i-8]), .I1(PP1[i-5]), .I2(PP0[i-1]),
                .I3(PP2[i-7]), .I4(PP1[i-4]), .I5(PP0[i]),
                .O(prop0[i])
            );
            LUT6 #(.INIT(64'hE80000E800E8E800)) fa1_gen_acc2 (
                .I0(PP2[i-8]), .I1(PP1[i-5]), .I2(PP0[i-1]),
                .I3(PP2[i-7]), .I4(PP1[i-4]), .I5(PP0[i]),
                .O(gen0[i])
            );
        end
        // All approximate when approximate_bit >= 22
        for (i = 8; (i < 22) && (approximate_bit >= 22); i = i+1) begin : fa1_all_app
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa1_prop_app2 (
                .I0(PP2[i-8]), .I1(PP1[i-5]), .I2(PP0[i-1]),
                .I3(PP2[i-7]), .I4(PP1[i-4]), .I5(PP0[i]),
                .O(prop0[i])
            );
            assign gen0[i] = PP0[i-1];
        end
    endgenerate
 
    //--- Bits [22..26]: type-B fixed cells (sign/MSB region) ---
    LUT6_2 #(.INIT(64'hE81717E800E8E800)) fa1_LUT22 (
        .I0(PP2[14]), .I1(PP1[17]), .I2(PP0[21]),
        .I3(PP2[15]), .I4(1'b1),    .I5(1'b1),
        .O6(prop0[22]), .O5(gen0[22])
    );
    LUT6_2 #(.INIT(64'hE81717E800E8E800)) fa1_LUT23 (
        .I0(PP2[15]), .I1(1'b1), .I2(1'b0),
        .I3(PP2[16]), .I4(1'b1), .I5(1'b1),
        .O6(prop0[23]), .O5(gen0[23])
    );
    LUT6_2 #(.INIT(64'hE81717E800E8E800)) fa1_LUT24 (
        .I0(PP2[16]), .I1(1'b1), .I2(1'b0),
        .I3(PP2[17]), .I4(1'b0), .I5(1'b1),
        .O6(prop0[24]), .O5(gen0[24])
    );
 
    assign prop0[25] = 1'b1;
    assign gen0[25]  = 1'b0;
    assign prop0[26] = 1'b1;
    assign gen0[26]  = 1'b0;
 
    //--- Carry Chain 1 ---
    wire [27:4] S;
    Carry_Chains_1 Carry_Chains_1 (
        .prop(prop0), .gen(gen0),
        .cin(1'b0),
        .product(S)
    );
 
    //==========================================================================
    // Partial Product Accumulation - Step 2
    // Combines S (from step 1), PP3, PP4
    //==========================================================================
    wire [31:10] prop1, gen1;
 
    //--- Bits [10..13]: boundary region ---
    generate
        if (approximate_bit <= 10) begin : step2_b10
            LUT6_2 #(.INIT(64'h7887877880080880)) fa2_L10 (
                .I0(1'b0), .I1(1'b0), .I2(1'b0),
                .I3(PP3[0]), .I4(S[10]), .I5(1'b1),
                .O6(prop1[10]), .O5(gen1[10])
            );
            LUT6_2 #(.INIT(64'h7887877880080880)) fa2_L11 (
                .I0(PP3[0]), .I1(S[10]), .I2(1'b0),
                .I3(PP3[1]), .I4(S[11]), .I5(1'b1),
                .O6(prop1[11]), .O5(gen1[11])
            );
            LUT6_2 #(.INIT(64'h7887877880080880)) fa2_L12 (
                .I0(PP3[1]), .I1(S[11]), .I2(1'b0),
                .I3(PP3[2]), .I4(S[12]), .I5(1'b1),
                .O6(prop1[12]), .O5(gen1[12])
            );
            LUT6_2 #(.INIT(64'h7887877880080880)) fa2_L13 (
                .I0(PP3[2]), .I1(S[12]), .I2(PP4[0]),
                .I3(PP3[3]), .I4(S[13]), .I5(1'b1),
                .O6(prop1[13]), .O5(gen1[13])
            );
        end
        if (approximate_bit == 11) begin : step2_b11
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa2_L10 (
                .I0(1'b0), .I1(1'b0), .I2(1'b0), .I3(1'b0),
                .I4(PP3[0]), .I5(S[10]),
                .O(prop1[10])
            );
            assign gen1[10] = 1'b0;
            LUT6_2 #(.INIT(64'h7887877880080880)) fa2_L11 (
                .I0(PP3[0]), .I1(S[10]), .I2(1'b0),
                .I3(PP3[1]), .I4(S[11]), .I5(1'b1),
                .O6(prop1[11]), .O5(gen1[11])
            );
            LUT6_2 #(.INIT(64'h7887877880080880)) fa2_L12 (
                .I0(PP3[1]), .I1(S[11]), .I2(1'b0),
                .I3(PP3[2]), .I4(S[12]), .I5(1'b1),
                .O6(prop1[12]), .O5(gen1[12])
            );
            LUT6_2 #(.INIT(64'h7887877880080880)) fa2_L13 (
                .I0(PP3[2]), .I1(S[12]), .I2(PP4[0]),
                .I3(PP3[3]), .I4(S[13]), .I5(1'b1),
                .O6(prop1[13]), .O5(gen1[13])
            );
        end
        if (approximate_bit == 12) begin : step2_b12
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa2_L10 (
                .I0(1'b0), .I1(1'b0), .I2(1'b0), .I3(1'b0),
                .I4(PP3[0]), .I5(S[10]),
                .O(prop1[10])
            );
            assign gen1[10] = 1'b0;
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa2_L11 (
                .I0(1'b0), .I1(PP3[0]), .I2(S[10]), .I3(1'b0),
                .I4(PP3[1]), .I5(S[11]),
                .O(prop1[11])
            );
            assign gen1[11] = S[10];
            LUT6_2 #(.INIT(64'h7887877880080880)) fa2_L12 (
                .I0(PP3[1]), .I1(S[11]), .I2(1'b0),
                .I3(PP3[2]), .I4(S[12]), .I5(1'b1),
                .O6(prop1[12]), .O5(gen1[12])
            );
            LUT6_2 #(.INIT(64'h7887877880080880)) fa2_L13 (
                .I0(PP3[2]), .I1(S[12]), .I2(PP4[0]),
                .I3(PP3[3]), .I4(S[13]), .I5(1'b1),
                .O6(prop1[13]), .O5(gen1[13])
            );
        end
        if (approximate_bit == 13) begin : step2_b13
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa2_L10 (
                .I0(1'b0), .I1(1'b0), .I2(1'b0), .I3(1'b0),
                .I4(PP3[0]), .I5(S[10]),
                .O(prop1[10])
            );
            assign gen1[10] = 1'b0;
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa2_L11 (
                .I0(1'b0), .I1(PP3[0]), .I2(S[10]), .I3(1'b0),
                .I4(PP3[1]), .I5(S[11]),
                .O(prop1[11])
            );
            assign gen1[11] = S[10];
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa2_L12 (
                .I0(1'b0), .I1(PP3[1]), .I2(S[11]), .I3(1'b0),
                .I4(PP3[2]), .I5(S[12]),
                .O(prop1[12])
            );
            assign gen1[12] = S[11];
            LUT6_2 #(.INIT(64'h7887877880080880)) fa2_L13 (
                .I0(PP3[2]), .I1(S[12]), .I2(PP4[0]),
                .I3(PP3[3]), .I4(S[13]), .I5(1'b1),
                .O6(prop1[13]), .O5(gen1[13])
            );
        end
        if (approximate_bit >= 14) begin : step2_b14
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa2_L10 (
                .I0(1'b0), .I1(1'b0), .I2(1'b0), .I3(1'b0),
                .I4(PP3[0]), .I5(S[10]),
                .O(prop1[10])
            );
            assign gen1[10] = 1'b0;
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa2_L11 (
                .I0(1'b0), .I1(PP3[0]), .I2(S[10]), .I3(1'b0),
                .I4(PP3[1]), .I5(S[11]),
                .O(prop1[11])
            );
            assign gen1[11] = S[10];
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa2_L12 (
                .I0(1'b0), .I1(PP3[1]), .I2(S[11]), .I3(1'b0),
                .I4(PP3[2]), .I5(S[12]),
                .O(prop1[12])
            );
            assign gen1[12] = S[11];
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa2_L13 (
                .I0(1'b0), .I1(PP3[2]), .I2(S[12]),
                .I3(PP4[0]), .I4(PP3[3]), .I5(S[13]),
                .O(prop1[13])
            );
            assign gen1[13] = S[12];
        end
    endgenerate
 
    //--- Bits [14..27]: type-A* and type-A ---
    generate
        // type-A* (approximate region)
        for (i = 14; (i < approximate_bit) && (approximate_bit > 14) && (approximate_bit < 28); i = i+1) begin : fa2_star
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa2_prop_star (
                .I0(PP4[i-14]), .I1(PP3[i-11]), .I2(S[i-1]),
                .I3(PP4[i-13]), .I4(PP3[i-10]), .I5(S[i]),
                .O(prop1[i])
            );
            assign gen1[i] = S[i-1];
        end
        // type-A (accurate region)
        for (i = approximate_bit; (i < 28) && (approximate_bit > 14) && (approximate_bit < 28); i = i+1) begin : fa2_acc
            LUT6 #(.INIT(64'h17E8E817E81717E8)) fa2_prop_acc (
                .I0(PP4[i-14]), .I1(PP3[i-11]), .I2(S[i-1]),
                .I3(PP4[i-13]), .I4(PP3[i-10]), .I5(S[i]),
                .O(prop1[i])
            );
            LUT6 #(.INIT(64'hE80000E800E8E800)) fa2_gen_acc (
                .I0(PP4[i-14]), .I1(PP3[i-11]), .I2(S[i-1]),
                .I3(PP4[i-13]), .I4(PP3[i-10]), .I5(S[i]),
                .O(gen1[i])
            );
        end
        // All accurate when approximate_bit <= 14
        for (i = 14; (i < 28) && (approximate_bit <= 14); i = i+1) begin : fa2_all_acc
            LUT6 #(.INIT(64'h17E8E817E81717E8)) fa2_prop_acc2 (
                .I0(PP4[i-14]), .I1(PP3[i-11]), .I2(S[i-1]),
                .I3(PP4[i-13]), .I4(PP3[i-10]), .I5(S[i]),
                .O(prop1[i])
            );
            LUT6 #(.INIT(64'hE80000E800E8E800)) fa2_gen_acc2 (
                .I0(PP4[i-14]), .I1(PP3[i-11]), .I2(S[i-1]),
                .I3(PP4[i-13]), .I4(PP3[i-10]), .I5(S[i]),
                .O(gen1[i])
            );
        end
        // All approximate when approximate_bit >= 28
        for (i = 14; (i < 28) && (approximate_bit >= 28); i = i+1) begin : fa2_all_app
            LUT6 #(.INIT(64'h1FF8F81FF81F1FF8)) fa2_prop_app2 (
                .I0(PP4[i-14]), .I1(PP3[i-11]), .I2(S[i-1]),
                .I3(PP4[i-13]), .I4(PP3[i-10]), .I5(S[i]),
                .O(prop1[i])
            );
            assign gen1[i] = S[i-1];
        end
    endgenerate
 
    //--- Bits [28..31]: type-B fixed cells (sign/MSB region) ---
    LUT6_2 #(.INIT(64'hE81717E800E8E800)) fa2_LUT28 (
        .I0(PP4[14]), .I1(PP3[17]), .I2(S[27]),
        .I3(PP4[15]), .I4(PP3[18]), .I5(1'b1),
        .O6(prop1[28]), .O5(gen1[28])
    );
    LUT6_2 #(.INIT(64'hE81717E800E8E800)) fa2_LUT29 (
        .I0(PP4[15]), .I1(PP3[18]), .I2(1'b0),
        .I3(PP4[16]), .I4(PP3[19]), .I5(1'b1),
        .O6(prop1[29]), .O5(gen1[29])
    );
    LUT6_2 #(.INIT(64'hE81717E800E8E800)) fa2_LUT30 (
        .I0(PP4[16]), .I1(PP3[19]), .I2(1'b0),
        .I3(PP4[17]), .I4(1'b0),    .I5(1'b1),
        .O6(prop1[30]), .O5(gen1[30])
    );
 
    assign prop1[31] = 1'b1;
    assign gen1[31]  = 1'b0;
 
    //--- Carry Chain 2 ---
    Carry_Chains_2 Carry_Chains_2 (
        .prop(prop1), .gen(gen1),
        .cin(1'b0),
        .product(product[31:10])
    );
 
    //--- Final product assembly ---
    assign product[9:4] = S[9:4];
    assign product[3:0] = PP0[3:0];  // LSBs directly from PP0 - no adder logic
 
endmodule