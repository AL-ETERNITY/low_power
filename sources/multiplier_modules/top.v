// ------------------------------------------------------------------------------
// Top-Level Wrapper
// Sets approximate_bit=18 for FABM f=18 configuration.
// This gives the target LUT and PDP reductions on xc7z010clg400-1.
// ------------------------------------------------------------------------------
module top (
    input  wire [15:0] a,
    input  wire [15:0] b,
    output wire [31:0] product
);
    Approxi_Multi #(.approximate_bit(10'd14)) ABM (
        .a(a),
        .b(b),
        .product(product)
    );
endmodule
