
`timescale 1ns/1ps

module testbench;

    parameter M = 4, K = 4, N = 4;
    parameter W = 8, A = 32;

    reg clk = 0, reset = 1;
    reg [M*W-1:0] a_in;
    reg [N*W-1:0] b_in;
    wire [M*N*A-1:0] c_out;

    Systolic #(M, N, W, A) dut (
        .clk(clk), .reset(reset),
        .a_in(a_in), .b_in(b_in), .c_flat(c_out)
    );

    always #5 clk = ~clk;

    reg signed [W-1:0] mat_a [0:M-1][0:K-1];
    reg signed [W-1:0] mat_b [0:K-1][0:N-1];
    reg signed [A-1:0] exp_c [0:M-1][0:N-1];

    integer i, j, k, t;
    integer cycles;
    reg done;

    function signed [W-1:0] a_val(input integer i, input integer t);
        begin
            if (t-i >= 0 && t-i < K)
                a_val = mat_a[i][t-i];
            else
                a_val = 0;
        end
    endfunction

    function signed [W-1:0] b_val(input integer j, input integer t);
        begin
            if (t-j >= 0 && t-j < K)
                b_val = mat_b[t-j][j];
            else
                b_val = 0;
        end
    endfunction

    function all_match(input dummy);
        integer r, c;
        begin
            all_match = 1;
            for (r = 0; r < M; r = r+1)
                for (c = 0; c < N; c = c+1)
                    if ($signed(c_out[(r*N+c)*A +: A]) !== exp_c[r][c])
                        all_match = 0;
        end
    endfunction

    initial begin

        $dumpfile("systolic.vcd");
        $dumpvars(0, testbench);

        for (i = 0; i < M; i = i+1)
            for (k = 0; k < K; k = k+1)
                mat_a[i][k] = (i*K+k)%13 - 6 + 7*(k==i);

        for (k = 0; k < K; k = k+1)
            for (j = 0; j < N; j = j+1)
                mat_b[k][j] = (k*N+j)%11 - 5 + 3*(j==k%N);

        for (i = 0; i < M; i = i+1)
            for (j = 0; j < N; j = j+1) begin
                exp_c[i][j] = 0;
                for (k = 0; k < K; k = k+1)
                    exp_c[i][j] = exp_c[i][j] +
                                  mat_a[i][k]*mat_b[k][j];
            end

        a_in = 0;
        b_in = 0;
        done = 0;
        cycles = 0;

        repeat (2) @(negedge clk);
        reset = 0;

        for (t = 0; t < K+M+N+6; t = t+1) begin

            for (i = 0; i < M; i = i+1)
                a_in[i*W +: W] = a_val(i,t);

            for (j = 0; j < N; j = j+1)
                b_in[j*W +: W] = b_val(j,t);

            @(posedge clk);
            #1;

            if (!done && all_match(0)) begin
                done = 1;
                cycles = t+1;
            end
        end

        $display("M=%0d K=%0d N=%0d", M,K,N);

        for (i = 0; i < M; i = i+1) begin
            for (j = 0; j < N; j = j+1)
                $write("%0d ", $signed(c_out[(i*N+j)*A +: A]));
            $write("\n");
        end

        if (done)
            $display("PASS: Correct after %0d cycles", cycles);
        else
            $display("FAIL");

        $finish;
    end

endmodule
