// cordic_unrolled.v
// Fully unrolled CORDIC datapath, circular rotation mode. Combinational.
// ITERATIONS cordic_stage instances in series; stage i rotates by +/- atan(2^-i).
//
// Input : angle, 16-bit signed angle code (full turn = 2^16), already reduced
//         to [-45 deg, 45 deg) by cordic_angle_reduce.
// Output: x_out, y_out, the final vector before rounding: 20-bit signed with
//         18 fraction bits (cos and sin of the reduced angle). Rounding to the
//         16-bit outputs and the quadrant fix are in cordic_output_restore.
// Constants (cordic_constants.vh) are set for the 20-bit internal formats.
// Full-circle registered core: cordic_unrolled_reg.v.
//
// Author: Said

module cordic_unrolled #(
    parameter integer ITERATIONS = 16   // number of micro-rotations, 1 .. 16
) (
    input  wire signed [15:0] angle,
    output wire signed [19:0] x_out,
    output wire signed [19:0] y_out
);

    `include "cordic_constants.vh"

    localparam integer W  = 20;   // x/y width, 18 fraction bits
    localparam integer ZW = 20;   // z width, 2^20 codes per turn

    // Values between stages: index 0 is the initial vector, index ITERATIONS the result.
    wire signed [W-1:0]  x [0:ITERATIONS];
    wire signed [W-1:0]  y [0:ITERATIONS];
    wire signed [ZW-1:0] z [0:ITERATIONS];

    // Initial vector: x = 1/gain pre-compensates the CORDIC gain
    assign x[0] = cordic_inverse_gain(ITERATIONS);
    assign y[0] = 0;
    assign z[0] = {angle, 4'b0000};   // 16-bit code -> 20-bit code (4 guard bits)

    genvar i;
    generate
        for (i = 0; i < ITERATIONS; i = i + 1) begin : stage
            cordic_stage #(.W(W), .ZW(ZW), .I(i), .ATAN(cordic_atan(i))) u (
                .x_in(x[i]),    .y_in(y[i]),    .z_in(z[i]),
                .x_out(x[i+1]), .y_out(y[i+1]), .z_out(z[i+1])
            );
        end
    endgenerate

    assign x_out = x[ITERATIONS];
    assign y_out = y[ITERATIONS];

endmodule
