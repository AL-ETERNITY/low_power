// ------------------------------------------------------------------------------
// Triple-A Generation: computes 3*A using a carry chain adder
// ------------------------------------------------------------------------------
module Triple_A_Generation (
    input  [15:0] a,
    output wire [16:0] tri_a
);
    parameter LUT_INIT = 64'h6666666688888888;
    wire [16:1] gen, prop;
    wire [16:1] cout, sum;
 
    genvar i;
    generate
        for (i = 1; i < 16; i = i+1) begin : tri_lut
            LUT6_2 #(.INIT(LUT_INIT)) Tri_A_LUT (
                .I0(a[i-1]), .I1(a[i]),
                .I2(1'b1),   .I3(1'b1), .I4(1'b1), .I5(1'b1),
                .O6(prop[i]), .O5(gen[i])
            );
        end
    endgenerate
 
    assign gen[16]  = 1'b0;
    assign prop[16] = 1'b0;
 
    CARRY4 CARRY4_inst (
        .CO(cout[4:1]), .O(sum[4:1]),
        .CI(1'b0),      .CYINIT(1'b0),
        .DI(gen[4:1]),  .S(prop[4:1])
    );
    CARRY4 CARRY4_inst0 (
        .CO(cout[8:5]), .O(sum[8:5]),
        .CI(cout[4]),   .CYINIT(1'b0),
        .DI(gen[8:5]),  .S(prop[8:5])
    );
    CARRY4 CARRY4_inst1 (
        .CO(cout[12:9]), .O(sum[12:9]),
        .CI(cout[8]),    .CYINIT(1'b0),
        .DI(gen[12:9]),  .S(prop[12:9])
    );
    CARRY4 CARRY4_inst2 (
        .CO(cout[16:13]), .O(sum[16:13]),
        .CI(cout[12]),    .CYINIT(1'b0),
        .DI(gen[16:13]),  .S(prop[16:13])
    );
 
    assign tri_a[16:0] = {sum[16:1], a[0]};
endmodule