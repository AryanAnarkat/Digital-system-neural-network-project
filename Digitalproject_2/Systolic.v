`timescale 1ns/1ps
// Structural M x N output-stationary systolic array (uses PE.v)
//   A rows enter from the left  (row i skewed by i cycles)
//   B cols enter from the top   (col j skewed by j cycles)
//   C[i][j] accumulates in PE(i,j) -> c_flat[(i*N+j)*A +: A]
module Systolic #(parameter M = 4,      // PE rows
                        parameter N = 4,      // PE columns
                        parameter W = 8,
                        parameter A = 32)
(
    input  wire               clk,
    input  wire               reset,
    input  wire [M*W-1:0]     a_in,     // one input per row (left edge)
    input  wire [N*W-1:0]     b_in,     // one input per column (top edge)
    output wire [M*N*A-1:0]   c_flat    // C[i][j] at [(i*N+j)*A +: A]
);
    wire signed [W-1:0] a_w [0:M-1][0:N];   // extra column = unused tail
    wire signed [W-1:0] b_w [0:M][0:N-1];   // extra row    = unused tail

    genvar i, j;
    generate
        for (i = 0; i < M; i = i + 1) begin : ROW_IN
            assign a_w[i][0] = a_in[i*W +: W];
        end
        for (j = 0; j < N; j = j + 1) begin : COL_IN
            assign b_w[0][j] = b_in[j*W +: W];
        end

        for (i = 0; i < M; i = i + 1) begin : R
            for (j = 0; j < N; j = j + 1) begin : C
                PE #(.W(W), .A(A)) pe_inst (
                    .clk  (clk),
                    .reset(reset),
                    .ain  (a_w[i][j]),
                    .bin  (b_w[i][j]),
                    .aout (a_w[i][j+1]),
                    .bout (b_w[i+1][j]),
                    .cout (c_flat[(i*N+j)*A +: A])
                );
            end
        end
    endgenerate
endmodule
