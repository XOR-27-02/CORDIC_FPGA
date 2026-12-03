`timescale 1ns/1ps            // time unit: #1 means 1 ns

module tb_cordic_unrolled_reg;

    // Part 1: one signal for each port
    reg                clk, rst, in_valid;
    reg  signed [15:0] angle;
    wire               out_valid;
    wire signed [15:0] cos_out, sin_out;

    // Part 2: the registered core
    cordic_unrolled_reg dut (
        .clk(clk), .rst(rst), .in_valid(in_valid), .angle(angle),
        .out_valid(out_valid), .cos_out(cos_out), .sin_out(sin_out)
    );

    // The clock: flips every 5 ns, so one period is 10 ns = 100 MHz
    initial clk = 0;
    always #5 clk = ~clk;

    // Bookkeeping: what was sent, and in which clock cycle
    reg signed [15:0] sent_angle [0:16383];
    integer           sent_cyc   [0:16383];
    integer cyc, n_sent, n_got, fails, bad_lat, k;
    localparam real PI = 3.141592653589793;
    real rad, err_cos, err_sin, max_err;

    always @(posedge clk) cyc = cyc + 1;   // counts rising edges

    // Driver: changes the inputs on the falling edge, half a period before
    // the rising edge that captures them (so there is no doubt which edge sees what)
    initial begin
        cyc = 0; n_sent = 0; n_got = 0; fails = 0; bad_lat = 0; max_err = 0;
        rst = 1; in_valid = 0; angle = 0;
        repeat (3) @(negedge clk);
        rst = 0;

        // One new angle every clock, all 16,384 codes in [-45 deg, 45 deg), back to back
        for (k = -8192; k <= 8191; k = k + 1) begin
            @(negedge clk);
            angle = k; in_valid = 1;
            sent_angle[n_sent] = k;
            sent_cyc[n_sent]   = cyc;       // rising edges so far; the result needs 2 more
            n_sent = n_sent + 1;
        end
        @(negedge clk);
        in_valid = 0;

        repeat (5) @(negedge clk);
        $display("sent %0d, got %0d, %0d over 4 LSB, %0d with latency not 2, max error %f LSB",
                 n_sent, n_got, fails, bad_lat, max_err);
        $finish;
    end

    // Checker: on each falling edge, look at what the last rising edge put out
    always @(negedge clk) begin
        if (out_valid) begin
            // results must come out in the order the angles went in, 2 edges later
            if (cyc - sent_cyc[n_got] != 2) bad_lat = bad_lat + 1;
            rad     = sent_angle[n_got] * 2.0 * PI / 65536.0;
            err_cos = cos_out - $cos(rad) * 16384.0;
            err_sin = sin_out - $sin(rad) * 16384.0;
            if (err_cos < 0) err_cos = -err_cos;
            if (err_sin < 0) err_sin = -err_sin;
            if (err_cos > max_err) max_err = err_cos;
            if (err_sin > max_err) max_err = err_sin;
            if (err_cos > 4.0 || err_sin > 4.0) begin
                fails = fails + 1;
                if (fails <= 5)
                    $display("FAIL angle %0d: cos %0d sin %0d", sent_angle[n_got], cos_out, sin_out);
            end
            n_got = n_got + 1;
        end
    end

endmodule
