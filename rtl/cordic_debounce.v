module cordic_debounce #(
    parameter integer STABLE_CYCLES = 1000000
) (
    input  wire clk,
    input  wire button,
    output reg  level = 1'b0
);
    localparam integer COUNTER_WIDTH = STABLE_CYCLES > 1 ? $clog2(STABLE_CYCLES) : 1;
    (* ASYNC_REG = "TRUE" *) reg meta = 1'b0, synced = 1'b0;
    reg [COUNTER_WIDTH-1:0] stable_count = 0;

    always @(posedge clk) begin
        meta <= button;
        synced <= meta;

        if (synced == level) begin
            stable_count <= 0;
        end else if (stable_count == STABLE_CYCLES - 1) begin
            level <= synced;
            stable_count <= 0;
        end else begin
            stable_count <= stable_count + 1'b1;
        end
    end
endmodule
