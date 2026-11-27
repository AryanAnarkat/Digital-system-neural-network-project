`timescale 1ns/1ps
// ============================================================
// Self-checking testbench for the MAC Processing Element (PE)
//   aout(t) = ain(t-1)
//   bout(t) = bin(t-1)
//   cout(t) = cout(t-1) + ain(t-1)*bin(t-1)
// ============================================================
module testbench;
    parameter W = 8, A = 32;

    reg clk = 0, reset = 1;
    reg  signed [W-1:0] ain = 0, bin = 0;
    wire signed [W-1:0] aout, bout;
    wire signed [A-1:0] cout;

    integer errors = 0;
    integer checks = 0;

    // Device under test (module name must be exactly "PE")
    PE #(W, A) dut (.clk(clk), .reset(reset), .ain(ain), .bin(bin),
                    .aout(aout), .bout(bout), .cout(cout));

    // 10 ns clock period
    always #5 clk = ~clk;

    // ---------------- Reference model ----------------
    reg signed [W-1:0] exp_a = 0, exp_b = 0;
    reg signed [A-1:0] exp_c = 0;
    // Inputs as seen at the last posedge (for readable logging)
    reg signed [W-1:0] smp_a = 0, smp_b = 0;

    always @(posedge clk) begin
        smp_a <= ain;
        smp_b <= bin;
        if (reset) begin
            exp_a <= 0; exp_b <= 0; exp_c <= 0;
        end else begin
            exp_a <= ain;
            exp_b <= bin;
            exp_c <= exp_c + ain * bin;
        end
    end

    // Compare on negedge (DUT outputs change only on posedge -> no race)
    always @(negedge clk) begin
        checks = checks + 1;
        if (aout !== exp_a || bout !== exp_b || cout !== exp_c) begin
            errors = errors + 1;
            $display("MISMATCH t=%0t ain=%0d bin=%0d | aout=%0d bout=%0d cout=%0d | exp %0d %0d %0d",
                     $time, smp_a, smp_b, aout, bout, cout, exp_a, exp_b, exp_c);
        end else
            $display("OK       t=%0t ain=%0d bin=%0d | aout=%0d bout=%0d cout=%0d",
                     $time, smp_a, smp_b, aout, bout, cout);
    end

    // ---------------- Stimulus tasks ----------------
    // Inputs change on negedge, so they are stable at the next posedge
    task apply(input signed [W-1:0] a, input signed [W-1:0] b);
        begin
            @(negedge clk);
            ain = a;
            bin = b;
        end
    endtask

    // Idle: zero inputs for n cycles (0*0 adds nothing, cout holds)
    task idle(input integer n);
        begin
            @(negedge clk);
            ain = 0;
            bin = 0;
            repeat (n - 1) @(negedge clk);
        end
    endtask

    // ---------------- Main stimulus ----------------
    initial begin
        $dumpfile("pe.vcd");
        $dumpvars(0, testbench);

        // Initial reset
        ain = 0; bin = 0;
        repeat (2) @(negedge clk);
        reset = 0;

        apply(  3,    4);   // cout -> 12
        apply(  2,    5);   // cout -> 22
        apply( -1,    6);   // cout -> 16      (negative x positive)
        apply( -7,   -3);   // cout -> 37      (negative x negative)
        apply(  0,    9);   // cout -> 37      (zero operand, cout holds)
        apply( 10,   10);   // cout -> 137
        apply(127,  127);   // cout -> 16266   (max positive)
        apply(-128, 127);   // cout -> 10      (min negative)

        idle(3);            // inputs = 0, cout holds at 10

        // Mid-run reset with nonzero inputs: reset must override them
        @(negedge clk);
        ain = 5; bin = 5;
        reset = 1;
        @(negedge clk);     // posedge with reset=1 happened: outputs all 0
        reset = 0;
        ain = 0; bin = 0;   // release reset with zero inputs

        // Resume after reset: cout restarts from 0
        apply(4, 4);        // cout -> 16
        apply(-2, 3);       // cout -> 10
        idle(3);
        @(negedge clk);

        // ---------------- Summary ----------------
        $display("----------------------------------------");
        $display("Checks: %0d   Errors: %0d", checks, errors);
        if (errors == 0) $display("PASS: PE matches the specified equations");
        else             $display("FAIL");
        $finish;
    end

endmodule