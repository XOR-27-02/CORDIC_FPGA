// cordic_unrolled_reg.v -- the unrolled core with registers at its input and output (owner: Said)
// The brief: "cascades all micro-rotations between input and output registers".
// One angle can go in every clock; its cos and sin come out 2 clocks later.
// A valid bit travels with the data, so the outside knows which outputs are real.
// Port names are a placeholder until the interface is agreed with Ishak.

module cordic_unrolled_reg (
    input  wire               clk,
    input  wire               rst,        // synchronous, active high: clears the valid bits
    input  wire               in_valid,   // 1 = "angle holds a real input this clock"
    input  wire signed [15:0] angle,      // reduced to [-45 deg, 45 deg)
    output reg                out_valid,  // 1 = "cos_out and sin_out are a real result"
    output reg  signed [15:0] cos_out,
    output reg  signed [15:0] sin_out
);

    // Input registers: hold the angle steady for the whole clock period
    reg               valid_r;
    reg signed [15:0] angle_r;

    // The combinational core between the two sets of registers
    wire signed [15:0] cos_c, sin_c;
    cordic_unrolled core (.angle(angle_r), .cos_out(cos_c), .sin_out(sin_c));

    // Every register updates at the clock's rising edge, all at once
    always @(posedge clk) begin
        if (rst) begin
            valid_r   <= 1'b0;
            out_valid <= 1'b0;
        end else begin
            // the valid bit moves one register along per clock
            valid_r   <= in_valid;
            out_valid <= valid_r;
        end

        // the data registers (no reset needed: valid says when they count)
        angle_r <= angle;
        cos_out <= cos_c;
        sin_out <= sin_c;
    end

endmodule
