module cordic_decimal_format #(
    parameter integer PRECISE = 0
) (
    input  wire                            clk,
    input  wire signed              [15:0] value,
    output wire        [(PRECISE ? 31 : 15):0] formatted
);
    localparam integer DIGITS = PRECISE ? 7 : 3;
    localparam integer BCD_WIDTH = 4 * DIGITS;
    localparam integer BITS_PER_STAGE = PRECISE ? 3 : 4;
    localparam integer STAGES = PRECISE ? 7 : 2;
    localparam integer BINARY_WIDTH = BITS_PER_STAGE * STAGES;

    reg [15:0] magnitude;
    reg [STAGES+1:0] sign_pipe;
    wire [BINARY_WIDTH-1:0] rounded;

    always @(posedge clk) begin
        magnitude <= value[15] ? -value : value;
        sign_pipe <= {sign_pipe[STAGES:0], value[15]};
    end

    generate
        if (PRECISE) begin : millionths
            // 10^6 / 2^14 = 15625 / 256. Add half before shifting to round.
            reg [28:0] scaled;
            always @(posedge clk)
                scaled <= magnitude * 29'd15625 + 29'd128;
            assign rounded = scaled[28:8];
        end else begin : hundredths
            reg [21:0] scaled;
            always @(posedge clk)
                scaled <= magnitude * 22'd100 + 22'd8192;
            assign rounded = scaled[21:14];
        end
    endgenerate

    function [BCD_WIDTH-1:0] append_bits;
        input [BCD_WIDTH-1:0] initial_bcd;
        input [BITS_PER_STAGE-1:0] binary;
        reg [BCD_WIDTH-1:0] bcd;
        integer bit_index, digit_index;
        begin
            bcd = initial_bcd;
            for (bit_index = BITS_PER_STAGE - 1; bit_index >= 0; bit_index = bit_index - 1) begin
                for (digit_index = 0; digit_index < DIGITS; digit_index = digit_index + 1)
                    if (bcd[4*digit_index +: 4] >= 4'd5)
                        bcd[4*digit_index +: 4] = bcd[4*digit_index +: 4] + 4'd3;
                bcd = {bcd[BCD_WIDTH-2:0], binary[bit_index]};
            end
            append_bits = bcd;
        end
    endfunction

    wire [BCD_WIDTH-1:0] digits [0:STAGES];
    wire [BINARY_WIDTH-1:0] binary [0:STAGES-1];
    assign digits[0] = 0;
    assign binary[0] = rounded;

    genvar stage;
    generate
        for (stage = 0; stage < STAGES; stage = stage + 1) begin : convert
            localparam integer HIGH_BIT = BINARY_WIDTH - stage * BITS_PER_STAGE - 1;
            reg [BCD_WIDTH-1:0] next_digits;
            always @(posedge clk)
                next_digits <= append_bits(digits[stage], binary[stage][HIGH_BIT -: BITS_PER_STAGE]);
            assign digits[stage+1] = next_digits;

            if (stage < STAGES - 1) begin : delay_bits
                reg [HIGH_BIT-BITS_PER_STAGE:0] remaining;
                always @(posedge clk)
                    remaining <= binary[stage][HIGH_BIT-BITS_PER_STAGE:0];
                assign binary[stage+1] = {{((stage+1)*BITS_PER_STAGE){1'b0}}, remaining};
            end
        end
    endgenerate

    // A encodes minus and F encodes a blank. Suppress negative zero.
    assign formatted = {(sign_pipe[STAGES+1] && digits[STAGES] != 0) ? 4'hA : 4'hF, digits[STAGES]};
endmodule
