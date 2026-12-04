// tb_cordic_unrolled.v
// Self-checking testbench for cordic_unrolled.
// Sweeps all 16,384 input codes in [-45 deg, 45 deg) and compares cos_out and
// sin_out with $cos and $sin. Pass criterion (project brief): error <= 4 LSB,
// with 1 LSB = 2^-14. Reports the number of failures and the maximum error.
//
// Author: Said

`timescale 1ns/1ps

module tb_cordic_unrolled;

    reg  signed [15:0] angle;
    wire signed [19:0] x, y;
    wire signed [15:0] cos_out, sin_out;

    // The datapath, then the shared rounding (quadrant 0: no sign fix)
    cordic_unrolled dut (.angle(angle), .x_out(x), .y_out(y));
    cordic_output_restore round (
        .x(x), .y(y), .quadrant(2'd0), .cosine(cos_out), .sine(sin_out)
    );

    localparam real PI = 3.141592653589793;
    real    rad, want_cos, want_sin, err_cos, err_sin, max_err;
    integer k, fails;

    // Applies one angle code and measures both errors in output LSBs.
    task check(input integer code);
        begin
            angle = code;
            #1;
            rad      = code * 2.0 * PI / 65536.0;     // angle code -> radians
            want_cos = $cos(rad) * 16384.0;           // reference, scaled by 2^14
            want_sin = $sin(rad) * 16384.0;
            err_cos  = cos_out - want_cos;
            err_sin  = sin_out - want_sin;
            if (err_cos < 0) err_cos = -err_cos;
            if (err_sin < 0) err_sin = -err_sin;
            if (err_cos > max_err) max_err = err_cos;
            if (err_sin > max_err) max_err = err_sin;
            if (err_cos > 4.0 || err_sin > 4.0) begin
                fails = fails + 1;
                if (fails <= 5)   // print the first few failures only
                    $display("FAIL code %0d: cos %0d sin %0d, errors %f %f LSB",
                             code, cos_out, sin_out, err_cos, err_sin);
            end
        end
    endtask

    initial begin
        max_err = 0;
        fails   = 0;

        // Spot check: 30 deg (code 5461)
        check(5461);
        $display("30 deg: cos %0d (want %.2f), sin %0d (want %.2f), errors %f %f LSB",
                 cos_out, want_cos, sin_out, want_sin, err_cos, err_sin);

        // Full sweep: [-45 deg, 45 deg) = codes -8192 .. 8191
        for (k = -8192; k <= 8191; k = k + 1)
            check(k);

        $display("checked 16384 codes: %0d over 4 LSB, max error %f LSB", fails, max_err);
        $finish;
    end

endmodule
