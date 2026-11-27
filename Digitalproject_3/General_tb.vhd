`timescale 1ns/1ps
--//------------------------------------------------------------------
--// Part C testbench: streams every 4x4 tile of one CNN layer through the
--// systolic array, compares with Python's golden result, logs hardware output.
--// Edit RP, KK, CP and the four file names for each layer (table in the report).
--//------------------------------------------------------------------

module tb_layer;
    parameter W = 8, A = 32;
    parameter RP = 676, KK = 9, CP = 8, NIMG = 100;   // set per layer
    parameter A_FILE = "layer1_A.hex";
    parameter B_FILE = "layer1_B.hex";
    parameter G_FILE = "layer1_C.hex";                // golden results from Python
    parameter O_FILE = "layer1_out.txt";              // hardware results

    reg clk = 0, reset = 1;
    reg  [4*W-1:0]  a_in, b_in;
    wire [16*A-1:0] c_flat;

    systolic_array #(4, 4, W, A) dut (.clk(clk), .reset(reset),
                                      .a_in(a_in), .b_in(b_in), .c_flat(c_flat));
    always #5 clk = ~clk;

    reg [W-1:0] Amem [0:NIMG*RP*KK-1];
    reg [W-1:0] Bmem [0:KK*CP-1];
    reg [A-1:0] Gmem [0:NIMG*RP*CP-1];

    integer img, rt, ct, t, i, j, r, c, errors, fd;
    integer cycles_total;

    initial begin
        $readmemh(A_FILE, Amem);
        $readmemh(B_FILE, Bmem);
        $readmemh(G_FILE, Gmem);
        fd = $fopen(O_FILE, "w");
        errors = 0; cycles_total = 0;
        a_in = 0; b_in = 0;

        for (img = 0; img < NIMG; img = img + 1)
          for (rt = 0; rt < RP/4; rt = rt + 1)
            for (ct = 0; ct < CP/4; ct = ct + 1) begin

--                // 1 cycle of reset clears all accumulators for this tile
                reset = 1; a_in = 0; b_in = 0;
                @(posedge clk); #1; reset = 0;

--                // stream the tile: KK + 6 clock cycles (K + M + N - 2)
                for (t = 0; t < KK + 6; t = t + 1) begin
                    for (i = 0; i < 4; i = i + 1) begin
                        if (t-i >= 0 && t-i < KK) begin
                            a_in[i*W +: W] = Amem[(img*RP + rt*4 + i)*KK + (t-i)];
                            b_in[i*W +: W] = Bmem[(t-i)*CP + ct*4 + i];
                        end else begin
                            a_in[i*W +: W] = 0;
                            b_in[i*W +: W] = 0;
                        end
                    end
                    @(posedge clk); #1;
                end
                cycles_total = cycles_total + KK + 7;

--                // read the 16 results of this tile
                for (i = 0; i < 4; i = i + 1)
                    for (j = 0; j < 4; j = j + 1) begin
                        r = rt*4 + i; c = ct*4 + j;
                        if (c_flat[(i*4+j)*A +: A] !== Gmem[(img*RP + r)*CP + c])
                            errors = errors + 1;
                        $fwrite(fd, "%0d %0d %0d %08x\n", img, r, c,
                                c_flat[(i*4+j)*A +: A]);
                    end
            end

        $fclose(fd);
        $display("%s: %0d mismatches, %0d total clock cycles", O_FILE, errors, cycles_total);
        if (errors == 0) $display("PASS"); else $display("FAIL");
        $finish;
    end
endmodule