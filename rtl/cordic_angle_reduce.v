module cordic_angle_reduce (
    input  wire signed [15:0] angle,
    output wire signed [15:0] residual,
    output wire        [1:0] quadrant
);
    // Adding one eighth-turn modulo a turn yields the quadrant in the high bits.
    // Subtracting one eighth-turn from the low 14 bits centers the residual.
    wire [15:0] biased_angle = angle + 16'd8192;
    wire signed [13:0] centered = biased_angle[13:0] ^ 14'h2000;

    assign quadrant = biased_angle[15:14];
    assign residual = {{2{centered[13]}}, centered};
endmodule
