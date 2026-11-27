
`timescale 1ns/1ps

module PE #(parameter W = 8, parameter A = 32)
(
    input wire clk,
    input wire reset,
    input wire signed [W-1:0] ain,
    input wire signed [W-1:0] bin,
    output reg signed [W-1:0] aout,
    output reg signed [W-1:0] bout,
    output reg signed [A-1:0] cout
);

    initial begin
        aout = 0;
        bout = 0;
        cout = 0;
    end

    always @(posedge clk) begin
        if (reset) begin
            aout <= 0;
            bout <= 0;
            cout <= 0;
        end
        else begin
            aout <= ain;
            bout <= bin;
            cout <= cout + ain * bin;
        end
    end

endmodule
