// cordic_unrolled_reg.v
// Full-circle CORDIC sin/cos core: coarse rotation and the combinational
// unrolled datapath between an input and an output register.
// Shared interface of brief v1.1, section 3.
//
//   input reg -> cordic_angle_reduce -> cordic_unrolled
//             -> cordic_output_restore (round, quadrant fix) -> output reg
//
// Throughput: one angle per clock (in_ready is always 1).
// Latency: 1 cycle (accepted at edge E, result valid just after edge E+1).
// A valid bit travels with the data and marks which outputs are real results.
//
// Author: Said

module cordic_unrolled_reg #(
    parameter integer ITERATIONS = 16
) (
    input  wire               clk,
    input  wire               rst,        // synchronous, active high; clears the valid bits
    input  wire signed [15:0] angle,      // full circle: [-180 deg, 180 deg)
    input  wire               in_valid,   // angle holds a real input this clock
    output wire               in_ready,   // always 1: accepts an angle every clock
    output wire               out_valid,  // cos_out and sin_out hold a real result
    output wire signed [15:0] cos_out,
    output wire signed [15:0] sin_out
);

    assign in_ready = 1'b1;

    // Input registers
    reg               valid_r;
    reg signed [15:0] angle_r;

    // Combinational path between the input and output registers
    wire signed [15:0] residual;
    wire        [1:0]  quadrant;
    wire signed [19:0] x, y;
    wire signed [15:0] cos_c, sin_c;

    cordic_angle_reduce reduce (.angle(angle_r), .residual(residual), .quadrant(quadrant));
    cordic_unrolled #(.ITERATIONS(ITERATIONS)) core (.angle(residual), .x_out(x), .y_out(y));
    cordic_output_restore restore (
        .x(x), .y(y), .quadrant(quadrant), .cosine(cos_c), .sine(sin_c)
    );

    // Output registers
    reg               valid_o;
    reg signed [15:0] cos_o, sin_o;

    always @(posedge clk) begin
        if (rst) begin
            valid_r <= 1'b0;
            valid_o <= 1'b0;
        end else begin
            valid_r <= in_valid;   // valid moves one register per clock
            valid_o <= valid_r;
        end

        // Data registers: no reset needed, the valid bit says when they count
        angle_r <= angle;
        cos_o   <= cos_c;
        sin_o   <= sin_c;
    end

    assign out_valid = valid_o;
    assign cos_out   = cos_o;
    assign sin_out   = sin_o;

endmodule
