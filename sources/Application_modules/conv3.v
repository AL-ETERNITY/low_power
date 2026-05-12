`timescale 1ns / 1ps

module conv3 #(
    parameter APPROX_BIT = 14
)(
    input        i_clk,
    input [71:0] i_pixel_data,
    input        i_pixel_data_valid,
    output reg [7:0] o_convolved_data,
    output reg   o_convolved_data_valid
);

    integer i;

    localparam signed [15:0] K = 16'sh4000; // 1 x 2^14 = 16384

    wire [15:0] ext_pixel [8:0];
    wire [31:0] prod      [8:0];

    genvar k;
    generate
        for (k = 0; k < 9; k = k+1) begin : gen_pix
            assign ext_pixel[k] = {8'b0, i_pixel_data[k*8+:8]};
        end
    endgenerate

    Approxi_Multi #(.approximate_bit(APPROX_BIT)) m0(.a(K),.b(ext_pixel[0]),.product(prod[0]));
    Approxi_Multi #(.approximate_bit(APPROX_BIT)) m1(.a(K),.b(ext_pixel[1]),.product(prod[1]));
    Approxi_Multi #(.approximate_bit(APPROX_BIT)) m2(.a(K),.b(ext_pixel[2]),.product(prod[2]));
    Approxi_Multi #(.approximate_bit(APPROX_BIT)) m3(.a(K),.b(ext_pixel[3]),.product(prod[3]));
    Approxi_Multi #(.approximate_bit(APPROX_BIT)) m4(.a(K),.b(ext_pixel[4]),.product(prod[4]));
    Approxi_Multi #(.approximate_bit(APPROX_BIT)) m5(.a(K),.b(ext_pixel[5]),.product(prod[5]));
    Approxi_Multi #(.approximate_bit(APPROX_BIT)) m6(.a(K),.b(ext_pixel[6]),.product(prod[6]));
    Approxi_Multi #(.approximate_bit(APPROX_BIT)) m7(.a(K),.b(ext_pixel[7]),.product(prod[7]));
    Approxi_Multi #(.approximate_bit(APPROX_BIT)) m8(.a(K),.b(ext_pixel[8]),.product(prod[8]));

    reg [7:0]  multData [8:0];
    reg        multDataValid;

    always @(posedge i_clk) begin
        for (i = 0; i < 9; i = i+1)
            multData[i] <= prod[i][21:14];
        multDataValid <= i_pixel_data_valid;
    end


    reg [11:0] sumDataInt;
    reg [11:0] sumData;
    reg        sumDataValid;

    always @(*) begin
        sumDataInt = 0;
        for (i = 0; i < 9; i = i+1)
            sumDataInt = sumDataInt + multData[i];
    end

    always @(posedge i_clk) begin
        sumData    <= sumDataInt;
        sumDataValid <= multDataValid;
    end


    always @(posedge i_clk) begin
        o_convolved_data       <= (sumData + 4'd4) / 4'd9;
        o_convolved_data_valid <= sumDataValid;
    end

endmodule
