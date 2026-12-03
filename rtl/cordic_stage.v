// cordic_stage.v
// One CORDIC micro-rotation, circular rotation mode. Combinational.
//
// Rotates (x, y) by +atan(2^-I) or -atan(2^-I), whichever drives z toward 0,
// and removes the applied angle from z:
//   z >= 0:  x' = x - (y >>> I),  y' = y + (x >>> I),  z' = z - ATAN
//   z <  0:  x' = x + (y >>> I),  y' = y - (x >>> I),  z' = z + ATAN
//
// Formats (default parameters):
//   x, y : signed, W bits, W-2 fraction bits (1.0 = 2^18)
//   z    : signed angle code, ZW bits (full turn = 2^ZW)
//
// Author: Said

module cordic_stage #(
    parameter W    = 20,      // x/y width
    parameter ZW   = 20,      // z width
    parameter I    = 0,       // iteration index = shift amount
    parameter ATAN = 131072   // atan(2^-I) as a ZW-bit angle code (default: 45 deg)
) (
    input  wire signed [W-1:0]  x_in,
    input  wire signed [W-1:0]  y_in,
    input  wire signed [ZW-1:0] z_in,
    output wire signed [W-1:0]  x_out,
    output wire signed [W-1:0]  y_out,
    output wire signed [ZW-1:0] z_out
);

    wire signed [W-1:0] x_shift = x_in >>> I;  // arithmetic shift: x * 2^-I
    wire signed [W-1:0] y_shift = y_in >>> I;  // arithmetic shift: y * 2^-I
    wire d_neg = z_in[ZW-1];                   // sign of z: 1 = negative, rotate clockwise

    assign x_out = d_neg ? (x_in + y_shift) : (x_in - y_shift);
    assign y_out = d_neg ? (y_in - x_shift) : (y_in + x_shift);
    assign z_out = d_neg ? (z_in + ATAN)    : (z_in - ATAN);

endmodule
