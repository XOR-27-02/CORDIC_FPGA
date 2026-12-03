module cordic_output_restore (
    input  wire signed [19:0] x,
    input  wire signed [19:0] y,
    input  wire        [1:0] quadrant,
    output reg  signed [15:0] cosine,
    output reg  signed [15:0] sine
);
    // Add half an output LSB before dropping guard bits. Ties round upward.
    wire signed [19:0] x_rounded = x + 20'sd8;
    wire signed [19:0] y_rounded = y + 20'sd8;
    wire signed [15:0] c = x_rounded[19:4];
    wire signed [15:0] s = y_rounded[19:4];

    always @* begin
        case (quadrant)
            2'd0: begin cosine = c;  sine = s;  end
            2'd1: begin cosine = -s; sine = c;  end
            2'd2: begin cosine = -c; sine = -s; end
            2'd3: begin cosine = s;  sine = -c; end
            default: begin cosine = 16'sbx; sine = 16'sbx; end
        endcase
    end
endmodule
