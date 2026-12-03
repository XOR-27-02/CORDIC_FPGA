`timescale 1ns/1ps            // time unit: #1 means 1 ns

module tb_cordic_unrolled;    // a testbench has no ports

    // Part 1: one signal for each port of cordic_unrolled
    reg  signed [15:0] angle;              // the testbench sets it: reg
    wire signed [15:0] cos_out, sin_out;   // the core drives them: wire (14 fraction bits)

    // Part 2: one copy of the core (all parameters at their defaults: 16 stages)
    cordic_unrolled dut (.angle(angle), .cos_out(cos_out), .sin_out(sin_out));

    // The right answers come from Verilog's own floating point ($cos, $sin).
    // real = a decimal number; it exists only in simulation, never in hardware.
    localparam real PI = 3.141592653589793;
    real    rad, want_cos, want_sin, err_cos, err_sin, max_err;
    integer k, fails;

    // Sets angle = code, waits, and measures both errors in output LSBs (2^-14).
    // The outputs are rounded to 14 fraction bits, so one step of them is one LSB.
    task check(input integer code);
        begin
            angle = code;
            #1;
            rad      = code * 2.0 * PI / 65536.0;     // angle code -> radians
            want_cos = $cos(rad) * 16384.0;           // the right answer, x 2^14
            want_sin = $sin(rad) * 16384.0;
            err_cos  = cos_out - want_cos;
            err_sin  = sin_out - want_sin;
            if (err_cos < 0) err_cos = -err_cos;      // distance, not direction
            if (err_sin < 0) err_sin = -err_sin;
            if (err_cos > max_err) max_err = err_cos;
            if (err_sin > max_err) max_err = err_sin;
            if (err_cos > 4.0 || err_sin > 4.0) begin
                fails = fails + 1;
                if (fails <= 5)
                    $display("FAIL code %0d: cos %0d sin %0d, errors %f %f LSB",
                             code, cos_out, sin_out, err_cos, err_sin);
            end
        end
    endtask

    // Part 3: the script
    initial begin
        max_err = 0;
        fails   = 0;

        // The session's finish line: 30 deg
        check(5461);
        $display("30 deg: cos %0d (want %.2f), sin %0d (want %.2f), errors %f %f LSB",
                 cos_out, want_cos, sin_out, want_sin, err_cos, err_sin);

        // Every code CORDIC is given: [-45 deg, 45 deg) = -8192 .. 8191
        for (k = -8192; k <= 8191; k = k + 1)
            check(k);

        $display("checked 16384 codes: %0d over 4 LSB, max error %f LSB", fails, max_err);
        $finish;
    end

endmodule
