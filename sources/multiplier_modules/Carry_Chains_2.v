// ------------------------------------------------------------------------------
// Carry Chain Stage 2: handles product bits [31:10]
// ------------------------------------------------------------------------------
module Carry_Chains_2 (
    input  [31:10] prop,
    input  [31:10] gen,
    input          cin,
    output wire [31:10] product
);
    wire [33:10] cout, sum;
 
    CARRY4 CARRY4_inst0 (
        .CO(cout[13:10]), .O(sum[13:10]),
        .CI(cin),         .CYINIT(1'b0),
        .DI(gen[13:10]),  .S(prop[13:10])
    );
    CARRY4 CARRY4_inst1 (
        .CO(cout[17:14]), .O(sum[17:14]),
        .CI(cout[13]),    .CYINIT(1'b0),
        .DI(gen[17:14]),  .S(prop[17:14])
    );
    CARRY4 CARRY4_inst2 (
        .CO(cout[21:18]), .O(sum[21:18]),
        .CI(cout[17]),    .CYINIT(1'b0),
        .DI(gen[21:18]),  .S(prop[21:18])
    );
    CARRY4 CARRY4_inst3 (
        .CO(cout[25:22]), .O(sum[25:22]),
        .CI(cout[21]),    .CYINIT(1'b0),
        .DI(gen[25:22]),  .S(prop[25:22])
    );
    CARRY4 CARRY4_inst4 (
        .CO(cout[29:26]), .O(sum[29:26]),
        .CI(cout[25]),    .CYINIT(1'b0),
        .DI(gen[29:26]),  .S(prop[29:26])
    );
    CARRY4 CARRY4_inst5 (
        .CO(cout[33:30]),          .O(sum[33:30]),
        .CI(cout[29]),             .CYINIT(1'b0),
        .DI({2'b0, gen[31:30]}),   .S({2'b0, prop[31:30]})
    );
 
    assign product[31:10] = sum[31:10];
endmodule