module cordic_nexys4 #(
    parameter integer DEBOUNCE_CYCLES = 1000000,
    parameter integer DIGIT_CYCLES = 25000
) (
    input  wire        clk,
    input  wire [15:0] sw,
    input  wire        btnC,
    input  wire        btnU,
    input  wire        btnD,
    output reg  [6:0]  seg = 7'h7F,
    output reg  [7:0]  an = 8'hFF,
    output wire        dp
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

    wire capture_level, reset_level, select_level;
    cordic_debounce #(.STABLE_CYCLES(DEBOUNCE_CYCLES)) capture_button (
        .clk(clk), .button(btnC), .level(capture_level)
    );
    cordic_debounce #(.STABLE_CYCLES(DEBOUNCE_CYCLES)) reset_button (
        .clk(clk), .button(btnU), .level(reset_level)
    );
    cordic_debounce #(.STABLE_CYCLES(DEBOUNCE_CYCLES)) select_button (
        .clk(clk), .button(btnD), .level(select_level)
    );

    wire rst = power_on_reset[3] || reset_level;
    reg capture_previous, select_previous;
    always @(posedge clk) begin
        capture_previous <= capture_level;
        select_previous <= select_level;
    end
    wire capture_press = capture_level && !capture_previous;
    wire select_press = select_level && !select_previous;

    reg signed [15:0] request_angle;
    reg request_valid;
    wire core_ready, result_valid;
    wire signed [15:0] cosine, sine;
    cordic_iterative core (
        .clk(clk), .rst(rst), .angle(request_angle), .in_valid(request_valid),
        .in_ready(core_ready), .out_valid(result_valid), .cos_out(cosine), .sin_out(sine)
    );

    reg [15:0] saved_cosine, saved_sine;
    reg show_sine, have_result;
    always @(posedge clk) begin
        if (rst) begin
            request_valid <= 1'b0;
            show_sine <= 1'b0;
            have_result <= 1'b0;
        end else begin
            if (core_ready)
                request_valid <= 1'b0;
            // A pending angle stays stable under backpressure.
            if (capture_press && (!request_valid || core_ready)) begin
                request_angle <= sw_sync;
                request_valid <= 1'b1;
            end
            if (select_press)
                show_sine <= !show_sine;
            if (result_valid) begin
                saved_cosine <= cosine;
                saved_sine <= sine;
                have_result <= 1'b1;
            end
        end
    end

    function [6:0] hex_segments;
        input [3:0] nibble;
        begin
            case (nibble) // Active-low {g,f,e,d,c,b,a}.
                4'h0: hex_segments = 7'b1000000;
                4'h1: hex_segments = 7'b1111001;
                4'h2: hex_segments = 7'b0100100;
                4'h3: hex_segments = 7'b0110000;
                4'h4: hex_segments = 7'b0011001;
                4'h5: hex_segments = 7'b0010010;
                4'h6: hex_segments = 7'b0000010;
                4'h7: hex_segments = 7'b1111000;
                4'h8: hex_segments = 7'b0000000;
                4'h9: hex_segments = 7'b0010000;
                4'hA: hex_segments = 7'b0001000;
                4'hB: hex_segments = 7'b0000011;
                4'hC: hex_segments = 7'b1000110;
                4'hD: hex_segments = 7'b0100001;
                4'hE: hex_segments = 7'b0000110;
                4'hF: hex_segments = 7'b0001110;
                default: hex_segments = 7'b1111111;
            endcase
        end
    endfunction

    wire [15:0] display_word = show_sine ? saved_sine : saved_cosine;
    reg [1:0] digit;
    // DIGIT_CYCLES must be at least 3 to give each digit blank, setup and on time.
    reg [$clog2(DIGIT_CYCLES)-1:0] scan_cycle;
    wire [3:0] display_nibble = display_word[{digit, 2'b00} +: 4];
    assign dp = 1'b1;

    always @(posedge clk) begin
        if (rst) begin
            scan_cycle <= 0;
            digit <= 0;
            seg <= 7'h7F;
            an <= 8'hFF;
        end else if (scan_cycle == DIGIT_CYCLES - 1) begin
            scan_cycle <= 0;
            digit <= digit + 2'd1;
            an <= 8'hFF;
        end else begin
            scan_cycle <= scan_cycle + 1'b1;
            // Change the segment lines with all anodes off, then enable one.
            if (scan_cycle == 0)
                seg <= hex_segments(display_nibble);
            if (scan_cycle == 1 && have_result)
                an <= ~(8'b1 << digit);
        end
    end
endmodule
