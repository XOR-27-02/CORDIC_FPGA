module cordic_nexys4 #(
    parameter integer DEBOUNCE_CYCLES = 1000000,
    parameter integer DIGIT_CYCLES = 25000,
    parameter integer UART_BIT_CYCLES = 868
) (
    input  wire        clk,
    input  wire [15:0] sw,
    input  wire        btnC,
    input  wire        btnU,
    input  wire        btnD,
    input  wire        btnL,
    input  wire        btnR,
    input  wire        uart_rx,
    output reg  [6:0]  seg = 7'h7F,
    output reg  [7:0]  an = 8'hFF,
    output reg         dp = 1'b1
);
    // Keep reset active for several clocks after FPGA configuration releases GWE.
    (* ASYNC_REG = "TRUE", SHREG_EXTRACT = "NO" *) reg [3:0] power_on_reset = 4'hF;
    always @(posedge clk)
        power_on_reset <= {power_on_reset[2:0], 1'b0};

    (* ASYNC_REG = "TRUE" *) reg [15:0] sw_meta, sw_sync;
    always @(posedge clk) begin
        sw_meta <= sw;
        sw_sync <= sw_meta;
    end

    localparam [1:0] MAIN = 2'd0, SIN = 2'd1, COS = 2'd2;
    wire capture_level, reset_level, main_level, sine_level, cosine_level;
    cordic_debounce #(.STABLE_CYCLES(DEBOUNCE_CYCLES)) capture_button (
        .clk(clk), .button(btnD), .level(capture_level)
    );
    cordic_debounce #(.STABLE_CYCLES(DEBOUNCE_CYCLES)) reset_button (
        .clk(clk), .button(btnU), .level(reset_level)
    );
    cordic_debounce #(.STABLE_CYCLES(DEBOUNCE_CYCLES)) main_button (
        .clk(clk), .button(btnC), .level(main_level)
    );
    cordic_debounce #(.STABLE_CYCLES(DEBOUNCE_CYCLES)) sine_button (
        .clk(clk), .button(btnL), .level(sine_level)
    );
    cordic_debounce #(.STABLE_CYCLES(DEBOUNCE_CYCLES)) cosine_button (
        .clk(clk), .button(btnR), .level(cosine_level)
    );

    wire rst = power_on_reset[3] || reset_level;
    wire [15:0] uart_angle;
    wire uart_angle_valid;
    cordic_uart_angle #(.BIT_CYCLES(UART_BIT_CYCLES)) serial_input (
        .clk(clk), .rst(rst), .uart_rx(uart_rx), .angle(uart_angle), .angle_valid(uart_angle_valid)
    );
    reg capture_previous, main_previous, sine_previous, cosine_previous;
    always @(posedge clk) begin
        capture_previous <= capture_level;
        main_previous <= main_level;
        sine_previous <= sine_level;
        cosine_previous <= cosine_level;
    end
    wire capture_press = capture_level && !capture_previous;

    reg signed [15:0] request_angle;
    reg request_valid;
    wire core_ready, result_valid;
    wire signed [15:0] cosine, sine;
    cordic_iterative core (
        .clk(clk), .rst(rst), .angle(request_angle), .in_valid(request_valid),
        .in_ready(core_ready), .out_valid(result_valid), .cos_out(cosine), .sin_out(sine)
    );

    reg [15:0] saved_cosine, saved_sine;
    reg [1:0] mode;
    reg have_result;
    always @(posedge clk) begin
        if (rst) begin
            request_valid <= 1'b0;
            mode <= MAIN;
            have_result <= 1'b0;
        end else begin
            if (core_ready)
                request_valid <= 1'b0;
            // A pending angle stays stable under backpressure.
            if ((uart_angle_valid || capture_press) && (!request_valid || core_ready)) begin
                request_angle <= uart_angle_valid ? uart_angle : sw_sync;
                request_valid <= 1'b1;
            end
            if (main_level && !main_previous)
                mode <= MAIN;
            else if (sine_level && !sine_previous)
                mode <= SIN;
            else if (cosine_level && !cosine_previous)
                mode <= COS;
            if (result_valid) begin
                saved_cosine <= cosine;
                saved_sine <= sine;
                have_result <= 1'b1;
            end
        end
    end

    function [6:0] decimal_segments;
        input [3:0] nibble;
        begin
            case (nibble) // Active-low {g,f,e,d,c,b,a}.
                4'd0: decimal_segments = 7'b1000000;
                4'd1: decimal_segments = 7'b1111001;
                4'd2: decimal_segments = 7'b0100100;
                4'd3: decimal_segments = 7'b0110000;
                4'd4: decimal_segments = 7'b0011001;
                4'd5: decimal_segments = 7'b0010010;
                4'd6: decimal_segments = 7'b0000010;
                4'd7: decimal_segments = 7'b1111000;
                4'd8: decimal_segments = 7'b0000000;
                4'd9: decimal_segments = 7'b0010000;
                4'hA: decimal_segments = 7'b0111111;
                default: decimal_segments = 7'b1111111;
            endcase
        end
    endfunction

    wire [15:0] formatted_cosine, formatted_sine;
    cordic_decimal_format cosine_format (.clk(clk), .value(saved_cosine), .formatted(formatted_cosine));
    cordic_decimal_format sine_format (.clk(clk), .value(saved_sine), .formatted(formatted_sine));
    wire [31:0] precise_cosine, precise_sine;
    cordic_decimal_format #(.PRECISE(1)) precise_cosine_format (
        .clk(clk), .value(saved_cosine), .formatted(precise_cosine)
    );
    cordic_decimal_format #(.PRECISE(1)) precise_sine_format (
        .clk(clk), .value(saved_sine), .formatted(precise_sine)
    );

    // Wait for the longest formatter pipeline before enabling the first frame.
    reg [8:0] format_valid;
    always @(posedge clk)
        if (rst) format_valid <= 0;
        else format_valid <= {format_valid[7:0], have_result};

    reg [31:0] display_word;
    reg [7:0] display_points;
    reg display_valid;
    reg [2:0] digit;
    // DIGIT_CYCLES must be at least 3 to give each digit blank, setup and on time.
    reg [$clog2(DIGIT_CYCLES)-1:0] scan_cycle;
    wire [3:0] display_nibble = display_word[{digit, 2'b00} +: 4];

    always @(posedge clk) begin
        if (rst) begin
            scan_cycle <= 0;
            digit <= 0;
            seg <= 7'h7F;
            an <= 8'hFF;
            dp <= 1'b1;
            display_valid <= 1'b0;
        end else if (scan_cycle == DIGIT_CYCLES - 1) begin
            scan_cycle <= 0;
            digit <= digit + 3'd1;
            an <= 8'hFF;
            if (digit == 3'd7 && format_valid[8]) begin
                case (mode)
                    SIN: display_word <= precise_sine;
                    COS: display_word <= precise_cosine;
                    default: display_word <= {formatted_sine, formatted_cosine};
                endcase
                display_points <= mode == MAIN ? 8'h44 : 8'h40;
                display_valid <= 1'b1;
            end
        end else begin
            scan_cycle <= scan_cycle + 1'b1;
            // Change the segment lines with all anodes off, then enable one.
            if (scan_cycle == 0) begin
                seg <= decimal_segments(display_nibble);
                dp <= !display_points[digit];
            end
            if (scan_cycle == 1 && display_valid)
                an <= ~(8'b1 << digit);
        end
    end
endmodule
