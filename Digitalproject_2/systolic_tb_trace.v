`timescale 1ns/1ps
module tb_trace;
    parameter W = 8, A = 32;
    parameter MAXN = 8192;                      // max elements per matrix
    parameter A_FILE = "A.txt";
    parameter B_FILE = "B.txt";
    parameter C_FILE = "C_hw.txt";

    reg clk = 0, reset = 1;
    reg  [4*W-1:0]  a_in, b_in;
    wire [16*A-1:0] c_flat;

    Systolic #(4, 4, W, A) dut (.clk(clk), .reset(reset),
                                      .a_in(a_in), .b_in(b_in), .c_flat(c_flat));
    always #5 clk = ~clk;

    reg signed [W-1:0] Amem [0:MAXN-1];
    reg signed [W-1:0] Bmem [0:MAXN-1];
    reg signed [A-1:0] Cmem [0:MAXN-1];         // hardware result
    reg signed [A-1:0] Gmem [0:MAXN-1];         // software reference

    integer fa, fb, fc, r;
    integer M, K, Kb, N, tmp;
    integer idx, rt, ct, t, i, j, p, q, row, col;
    integer errors, tiles;

    initial begin
        // ---- read A: first two numbers are m, n ----
        fa = $fopen(A_FILE, "r");
        if (fa == 0) begin $display("cannot open %s", A_FILE); $finish; end
        r = $fscanf(fa, "%d %d", M, K);
        for (idx = 0; idx < M*K; idx = idx + 1) begin
            r = $fscanf(fa, "%d", tmp);
            Amem[idx] = tmp;
        end
        $fclose(fa);

        // ---- read B ----
        fb = $fopen(B_FILE, "r");
        if (fb == 0) begin $display("cannot open %s", B_FILE); $finish; end
        r = $fscanf(fb, "%d %d", Kb, N);
        for (idx = 0; idx < Kb*N; idx = idx + 1) begin
            r = $fscanf(fb, "%d", tmp);
            Bmem[idx] = tmp;
        end
        $fclose(fb);

        if (K != Kb) begin
            $display("ERROR: A is %0dx%0d, B is %0dx%0d, inner dims differ", M, K, Kb, N);
            $finish;
        end
        $display("A = %0dx%0d, B = %0dx%0d, C = %0dx%0d", M, K, K, N, M, N);

        // ---- software reference ----
        for (p = 0; p < M; p = p + 1)
            for (q = 0; q < N; q = q + 1) begin
                Gmem[p*N+q] = 0;
                for (idx = 0; idx < K; idx = idx + 1)
                    Gmem[p*N+q] = Gmem[p*N+q] + Amem[p*K+idx] * Bmem[idx*N+q];
            end

        // ---- run on the 4x4 array, tile by tile ----
        a_in = 0; b_in = 0; tiles = 0;
        repeat (2) @(negedge clk);
        for (rt = 0; rt < (M+3)/4; rt = rt + 1)
          for (ct = 0; ct < (N+3)/4; ct = ct + 1) begin
              reset = 1; a_in = 0; b_in = 0;          // clear accumulators
              @(posedge clk); #1; reset = 0;

              for (t = 0; t < K + 6; t = t + 1) begin  // K + 4 + 4 - 2
                  for (i = 0; i < 4; i = i + 1) begin
                      row = rt*4 + i;
                      col = ct*4 + i;
                      if (t-i >= 0 && t-i < K && row < M)
                          a_in[i*W +: W] = Amem[row*K + (t-i)];
                      else
                          a_in[i*W +: W] = 0;
                      if (t-i >= 0 && t-i < K && col < N)
                          b_in[i*W +: W] = Bmem[(t-i)*N + col];
                      else
                          b_in[i*W +: W] = 0;
                  end
                  @(posedge clk); #1;
              end
              tiles = tiles + 1;

              for (i = 0; i < 4; i = i + 1)
                  for (j = 0; j < 4; j = j + 1)
                      if (rt*4+i < M && ct*4+j < N)
                          Cmem[(rt*4+i)*N + ct*4+j] = c_flat[(i*4+j)*A +: A];
          end

        // ---- compare and write C in the same trace format ----
        errors = 0;
        fc = $fopen(C_FILE, "w");
        $fwrite(fc, "%0d %0d\n", M, N);

        for (p = 0; p < M; p = p + 1) begin
            for (q = 0; q < N; q = q + 1) begin
                if (Cmem[p*N+q] !== Gmem[p*N+q]) errors = errors + 1;
                $fwrite(fc, "%0d ", Cmem[p*N+q]);
            end
            $fwrite(fc, "\n");
        end
        $fclose(fc);

        $display("tiles = %0d, cycles per tile = %0d (K+6)", tiles, K+6);
        if (errors == 0) $display("PASS: hardware result matches reference");
        else             $display("FAIL: %0d mismatches", errors);
        $finish;
    end
endmodule