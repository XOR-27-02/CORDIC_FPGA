// cordic_stage.v -- one CORDIC micro-rotation, rotation mode (owner: Said)
// Turns (x, y) by +a_i or -a_i, whichever brings z closer to 0,
// and removes that angle from z. The unrolled core chains 16 of these.
// Widths from Ishak's proposed spec (Dec 3), 4 guard bits each:
// x, y: 20 bits, 18 fraction bits (1.0 = 2^18 = 262144).
// z: 20-bit angle code (360 deg = 2^20 = 1048576).
// No clock: this is combinational logic.

module cordic_stage #(
    parameter W    = 20,      // width of x and y (XY_WIDTH)
    parameter ZW   = 20,      // width of z (Z_WIDTH)
    parameter I    = 0,       // stage number = shift amount
    parameter ATAN = 131072   // a_i as a 20-bit angle code (a_0 = 45 deg = 2^20 / 8)
) (
    input  wire signed [W-1:0]  x_in,
    input  wire signed [W-1:0]  y_in,
    input  wire signed [ZW-1:0] z_in,
    output wire signed [W-1:0]  x_out,
    output wire signed [W-1:0]  y_out,
    output wire signed [ZW-1:0] z_out
);

    wire signed [W-1:0] x_shift = x_in >>> I;  // x * 2^-i
    wire signed [W-1:0] y_shift = y_in >>> I;  // y * 2^-i
    wire d_neg = z_in[ZW-1];                   // sign bit of z: 1 means z < 0, so d = -1

    // d = -1 (z < 0): turn the other way, add the angle back to z
    assign x_out = d_neg ? (x_in + y_shift) : (x_in - y_shift);
    assign y_out = d_neg ? (y_in - x_shift) : (y_in + x_shift);
    assign z_out = d_neg ? (z_in + ATAN)    : (z_in - ATAN);

endmodule
