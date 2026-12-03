// cordic_unrolled_reg.v
// Unrolled CORDIC core (cordic_unrolled) between input and output registers.
// Throughput: one angle per clock. Latency: 2 clocks.
// A valid bit travels with the data and marks which outputs are real results.
//
// TODO: port names (in_valid, out_valid) are provisional until the shared
//       valid/ready interface is fixed.
//
// Author: Said

module cordic_unrolled_reg (
    input  wire               clk,
    input  wire               rst,        // synchronous, active high; clears the valid bits
    input  wire               in_valid,   // angle holds a real input this clock
    input  wire signed [15:0] angle,      // reduced to [-45 deg, 45 deg)
    output reg                out_valid,  // cos_out and sin_out hold a real result
    output reg  signed [15:0] cos_out,
    output reg  signed [15:0] sin_out
);

    // Input registers
    reg               valid_r;
    reg signed [15:0] angle_r;

    // Combinational core between the input and output registers
    wire signed [15:0] cos_c, sin_c;
    cordic_unrolled core (.angle(angle_r), .cos_out(cos_c), .sin_out(sin_c));

    always @(posedge clk) begin
        if (rst) begin
            valid_r   <= 1'b0;
            out_valid <= 1'b0;
        end else begin
            valid_r   <= in_valid;   // valid moves one register per clock
            out_valid <= valid_r;
        end

        // Data registers: no reset needed, the valid bit says when they count
        angle_r <= angle;
        cos_out <= cos_c;
        sin_out <= sin_c;
    end

endmodule
