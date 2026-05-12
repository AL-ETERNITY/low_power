// ------------------------------------------------------------------------------
// Carry Chain Stage 1: handles product bits [27:4]
// ------------------------------------------------------------------------------
module Carry_Chains_1 (
    input  [26:4] prop,
    input  [26:4] gen,
    input         cin,
    output wire [27:4] product
);
    wire [27:4] cout, sum;
 
    CARRY4 CARRY4_inst0 (
        .CO(cout[7:4]),  .O(sum[7:4]),
        .CI(cin),        .CYINIT(1'b0),
        .DI(gen[7:4]),   .S(prop[7:4])
    );
    CARRY4 CARRY4_inst1 (
        .CO(cout[11:8]), .O(sum[11:8]),
        .CI(cout[7]),    .CYINIT(1'b0),
        .DI(gen[11:8]),  .S(prop[11:8])
    );
    CARRY4 CARRY4_inst2 (
        .CO(cout[15:12]), .O(sum[15:12]),
        .CI(cout[11]),    .CYINIT(1'b0),
        .DI(gen[15:12]),  .S(prop[15:12])
    );
    CARRY4 CARRY4_inst3 (
        .CO(cout[19:16]),          .O(sum[19:16]),
        .CI(cout[15]),             .CYINIT(1'b0),
        .DI({2'b0, gen[17:16]}),   .S({2'b0, prop[17:16]})
    );
    CARRY4 CARRY4_inst4 (
        .CO(cout[23:20]), .O(sum[23:20]),
        .CI(cout[19]),    .CYINIT(1'b0),
        .DI(gen[23:20]),  .S(prop[23:20])
    );
    CARRY4 CARRY4_inst5 (
        .CO(cout[27:24]),          .O(sum[27:24]),
        .CI(cout[23]),             .CYINIT(1'b0),
        .DI({1'b0, gen[26:24]}),   .S({1'b0, prop[26:24]})
    );
 
    assign product[27:4] = sum[27:4];
endmodule