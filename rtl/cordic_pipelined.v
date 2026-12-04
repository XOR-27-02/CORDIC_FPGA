// cordic_pipelined.v
// Full-circle CORDIC sin/cos core, pipelined: a register after every
// micro-rotation. Shared interface of brief v1.1, section 3.
//
//   input reg -> cordic_angle_reduce -> stage 0 -> reg -> stage 1 -> reg -> ...
//             -> stage ITERATIONS-1 -> reg
//             -> cordic_output_restore (round, quadrant fix) -> output reg
//
// Every pipeline register holds one sample: x, y, z, its quadrant and its
// valid bit, so each result leaves with the right sign fix and valid.
// Throughput: one angle per clock (in_ready is always 1).
// Latency: ITERATIONS + 1 cycles (17 at the default), counted as in the brief:
// accepted at edge E, result valid just after edge E + ITERATIONS + 1.
//
// Author: Said

module cordic_pipelined #(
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

    `include "cordic_constants.vh"

    localparam integer W  = 20;   // x/y width, 18 fraction bits
    localparam integer ZW = 20;   // z width, 2^20 codes per turn

    assign in_ready = 1'b1;

    // Input registers
    reg               valid_r;
    reg signed [15:0] angle_r;

    always @(posedge clk) begin
        if (rst) valid_r <= 1'b0;
        else     valid_r <= in_valid;
        angle_r <= angle;
    end

    wire signed [15:0] residual;
    wire        [1:0]  quadrant;
    cordic_angle_reduce reduce (.angle(angle_r), .residual(residual), .quadrant(quadrant));

    // Sample entering stage i: index 0 comes from the input register,
    // index i+1 is the pipeline register after stage i.
    wire signed [W-1:0]  x [0:ITERATIONS];
    wire signed [W-1:0]  y [0:ITERATIONS];
    wire signed [ZW-1:0] z [0:ITERATIONS];
    wire        [1:0]    q [0:ITERATIONS];
    wire                 v [0:ITERATIONS];

    assign x[0] = cordic_inverse_gain(ITERATIONS);
    assign y[0] = 0;
    assign z[0] = {residual, 4'b0000};   // 16-bit code -> 20-bit code
    assign q[0] = quadrant;
    assign v[0] = valid_r;

    genvar i;
    generate
        for (i = 0; i < ITERATIONS; i = i + 1) begin : stage
            wire signed [W-1:0]  x_n, y_n;
            wire signed [ZW-1:0] z_n;

            cordic_stage #(.W(W), .ZW(ZW), .I(i), .ATAN(cordic_atan(i))) u (
                .x_in(x[i]),  .y_in(y[i]),  .z_in(z[i]),
                .x_out(x_n),  .y_out(y_n),  .z_out(z_n)
            );

            // Pipeline register: the whole sample moves on together
            reg signed [W-1:0]  x_r, y_r;
            reg signed [ZW-1:0] z_r;
            reg        [1:0]    q_r;
            reg                 v_r;

            always @(posedge clk) begin
                if (rst) v_r <= 1'b0;
                else     v_r <= v[i];
                x_r <= x_n;
                y_r <= y_n;
                z_r <= z_n;
                q_r <= q[i];
            end

            assign x[i+1] = x_r;
            assign y[i+1] = y_r;
            assign z[i+1] = z_r;
            assign q[i+1] = q_r;
            assign v[i+1] = v_r;
        end
    endgenerate

    // Rounding and quadrant fix for the sample leaving the last stage
    wire signed [15:0] cos_c, sin_c;
    cordic_output_restore restore (
        .x(x[ITERATIONS]), .y(y[ITERATIONS]), .quadrant(q[ITERATIONS]),
        .cosine(cos_c), .sine(sin_c)
    );

    // Output registers
    reg               valid_o;
    reg signed [15:0] cos_o, sin_o;

    always @(posedge clk) begin
        if (rst) valid_o <= 1'b0;
        else     valid_o <= v[ITERATIONS];
        cos_o <= cos_c;
        sin_o <= sin_c;
    end

    assign out_valid = valid_o;
    assign cos_out   = cos_o;
    assign sin_out   = sin_o;

endmodule
