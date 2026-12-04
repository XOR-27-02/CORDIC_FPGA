module cordic_uart_angle #(
    parameter integer BIT_CYCLES = 868  // 115200 baud at 100 MHz, 8N1
) (
    input  wire        clk,
    input  wire        rst,
    input  wire        uart_rx,
    output reg  [15:0] angle,
    output reg         angle_valid
);
    localparam [1:0] IDLE = 0, START = 1, DATA = 2, STOP = 3;
    (* ASYNC_REG = "TRUE" *) reg rx_meta = 1'b1, rx_sync = 1'b1;
    reg [1:0] state;
    reg [$clog2(BIT_CYCLES)-1:0] bit_timer;
    reg [2:0] bit_index;
    reg [7:0] received;
    reg byte_valid, framing_error;

    always @(posedge clk) begin
        rx_meta <= uart_rx;
        rx_sync <= rx_meta;
        byte_valid <= 1'b0;
        framing_error <= 1'b0;
        if (rst) begin
            state <= IDLE;
        end else if (state == IDLE) begin
            if (!rx_sync) begin
                state <= START;
                bit_timer <= BIT_CYCLES / 2 - 1;
            end
        end else if (bit_timer != 0) begin
            bit_timer <= bit_timer - 1'b1;
        end else begin
            bit_timer <= BIT_CYCLES - 1;
            case (state)
                START: begin
                    state <= rx_sync ? IDLE : DATA;
                    bit_index <= 0;
                end
                DATA: begin
                    received <= {rx_sync, received[7:1]};
                    bit_index <= bit_index + 1'b1;
                    if (bit_index == 3'd7) state <= STOP;
                end
                STOP: begin
                    state <= IDLE;
                    byte_valid <= rx_sync;
                    framing_error <= !rx_sync;
                end
                default: state <= IDLE;
            endcase
        end
    end

    wire is_digit = received >= "0" && received <= "9";
    wire is_upper = received >= "A" && received <= "F";
    wire is_lower = received >= "a" && received <= "f";
    wire [3:0] nibble = is_digit ? received - "0"
                                 : (is_upper ? received - "A" + 4'd10
                                             : received - "a" + 4'd10);
    reg [15:0] line_word;
    reg [2:0] digit_count;
    reg line_error;

    // A command is exactly four ASCII hex digits followed by LF. CR is
    // allowed before LF. A bad or incomplete line never changes the display.
    always @(posedge clk) begin
        angle_valid <= 1'b0;
        if (rst) begin
            digit_count <= 0;
            line_error <= 1'b0;
        end else if (framing_error) begin
            line_error <= 1'b1;
        end else if (byte_valid) begin
            if (received == 8'h0A) begin
                if (digit_count == 3'd4 && !line_error) begin
                    angle <= line_word;
                    angle_valid <= 1'b1;
                end
                digit_count <= 0;
                line_error <= 1'b0;
            end else if (received != 8'h0D || digit_count != 3'd4) begin
                if (!line_error && digit_count < 3'd4 && (is_digit || is_upper || is_lower)) begin
                    line_word <= {line_word[11:0], nibble};
                    digit_count <= digit_count + 1'b1;
                end else begin
                    line_error <= 1'b1;
                end
            end
        end
    end
endmodule
