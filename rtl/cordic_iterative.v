module cordic_iterative #(
    parameter integer ITERATIONS = 16
) (
    input  wire               clk,
    input  wire               rst,
    input  wire signed [15:0] angle,
    input  wire               in_valid,
    output wire               in_ready,
    output reg                out_valid,
    output reg  signed [15:0] cos_out,
    output reg  signed [15:0] sin_out
);
    `include "cordic_constants.vh"

    localparam [3:0] LAST_STAGE = ITERATIONS - 1;
    localparam signed [19:0] INITIAL_X = cordic_inverse_gain(ITERATIONS);

    generate
        if (ITERATIONS < 1 || ITERATIONS > 16) begin : invalid_iterations
            initial $fatal(1, "ITERATIONS must be in the range 1 to 16");
        end
    endgenerate

    reg rotating, round_pending;
    reg [3:0] stage;
    reg [1:0] saved_quadrant;
    reg signed [19:0] x, y, z;

    wire signed [15:0] reduced_angle;
    wire [1:0] quadrant;
    cordic_angle_reduce reduce (
        .angle(angle), .residual(reduced_angle), .quadrant(quadrant)
    );

    wire signed [19:0] x_shift = x >>> stage;
    wire signed [19:0] y_shift = y >>> stage;
    wire signed [19:0] atan_code = cordic_atan(stage);

    wire signed [15:0] restored_cosine, restored_sine;
    cordic_output_restore restore (
        .x(x), .y(y), .quadrant(saved_quadrant),
        .cosine(restored_cosine), .sine(restored_sine)
    );

    assign in_ready = !rotating;

    always @(posedge clk) begin
        if (rst) begin
            rotating <= 1'b0;
            round_pending <= 1'b0;
            out_valid <= 1'b0;
        end else begin
            // The output edge can also accept the next angle. The old x, y,
            // and quadrant feed the result registers before the new values land.
            out_valid <= round_pending;
            round_pending <= 1'b0;
            if (round_pending) begin
                cos_out <= restored_cosine;
                sin_out <= restored_sine;
            end

            if (in_valid && in_ready) begin
                x <= INITIAL_X;
                y <= 20'sd0;
                z <= {reduced_angle, 4'b0};
                saved_quadrant <= quadrant;
                stage <= 4'd0;
                rotating <= 1'b1;
            end else if (rotating) begin
                if (z[19]) begin
                    x <= x + y_shift;
                    y <= y - x_shift;
                    z <= z + atan_code;
                end else begin
                    x <= x - y_shift;
                    y <= y + x_shift;
                    z <= z - atan_code;
                end

                if (stage == LAST_STAGE) begin
                    rotating <= 1'b0;
                    round_pending <= 1'b1;
                end else begin
                    stage <= stage + 4'd1;
                end
            end
        end
    end
endmodule
