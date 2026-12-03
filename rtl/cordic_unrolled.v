// cordic_unrolled.v -- combinational unrolled CORDIC core (owner: Said)
// N copies of cordic_stage in a row: copy i does row i of the table.
// In:  angle, a 16-bit angle code already reduced to [-45 deg, 45 deg)
//      (the shared coarse rotation, built later, does that).
// Out: cos and sin, 16 bits with 14 fraction bits (the brief's output format),
//      rounded to nearest from the 18 fraction bits inside.
// No clock: cordic_unrolled_reg.v puts the input/output registers around it.

module cordic_unrolled #(
    parameter N  = 16,        // number of stages (ITERATIONS)
    parameter W  = 20,        // width of x and y (XY_WIDTH), 18 fraction bits
    parameter ZW = 20,        // width of z (Z_WIDTH)
    parameter K  = 159188     // K = 0.607253 as 18-fraction-bit fixed point
) (
    input  wire signed [15:0] angle,
    output wire signed [15:0] cos_out,
    output wire signed [15:0] sin_out
);

    // a_i = atan(2^-i) as a 20-bit angle code (360 deg = 2^20)
    function integer atan_code(input integer i);
        case (i)
            0:  atan_code = 131072;   // 45.00000 deg
            1:  atan_code = 77376;    // 26.56505 deg
            2:  atan_code = 40884;    // 14.03624 deg
            3:  atan_code = 20753;    //  7.12502 deg
            4:  atan_code = 10417;    //  3.57633 deg
            5:  atan_code = 5213;     //  1.78991 deg
            6:  atan_code = 2607;     //  0.89517 deg
            7:  atan_code = 1304;     //  0.44761 deg
            8:  atan_code = 652;      //  0.22381 deg
            9:  atan_code = 326;      //  0.11191 deg
            10: atan_code = 163;      //  0.05595 deg
            11: atan_code = 81;       //  0.02798 deg
            12: atan_code = 41;       //  0.01399 deg
            13: atan_code = 20;       //  0.00699 deg
            14: atan_code = 10;       //  0.00350 deg
            15: atan_code = 5;        //  0.00175 deg
            default: atan_code = 0;
        endcase
    endfunction

    // The values between stages: [0] is the start row, [N] is after the last stage.
    wire signed [W-1:0]  x [0:N];
    wire signed [W-1:0]  y [0:N];
    wire signed [ZW-1:0] z [0:N];

    // The start row: x = K (cancels the stretch), y = 0, z = the angle
    assign x[0] = K;
    assign y[0] = 0;
    assign z[0] = {angle, 4'b0000};   // 16-bit code -> 20-bit code (x16, 4 guard bits below)

    // N copies of the stage, one per row
    genvar i;
    generate
        for (i = 0; i < N; i = i + 1) begin : stage
            cordic_stage #(.W(W), .ZW(ZW), .I(i), .ATAN(atan_code(i))) u (
                // copy i: row i in, row i+1 out
                .x_in(x[i]),    .y_in(y[i]),    .z_in(z[i]),
                .x_out(x[i+1]), .y_out(y[i+1]), .z_out(z[i+1])
            );
        end
    endgenerate

    // Output rounding: 18 fraction bits -> 14, to the nearest output step.
    localparam integer DROP = W - 16;          // bits dropped at the bottom: 4 (the guard bits)
    localparam integer HALF = 1 << (DROP - 1); // 8 = half an output LSB, in 2^-18 steps

    // Add half an output LSB, then drop the bottom DROP bits: round to nearest.
    // (Written by the tutor on Dec 3; Said to go through it after the FPGA days.)
    wire signed [W-1:0] cos_sum = x[N] + HALF;
    wire signed [W-1:0] sin_sum = y[N] + HALF;
    assign cos_out = cos_sum[W-1:DROP];
    assign sin_out = sin_sum[W-1:DROP];

endmodule
