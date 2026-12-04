`timescale 1ns/1ps

module tb_cordic_nexys4;
    parameter integer UART_BIT_CYCLES = 16;
    localparam [6:0] ZERO = 7'b1000000, ONE = 7'b1111001, SEVEN = 7'b1111000;
    localparam [6:0] TWO = 7'b0100100, NINE = 7'b0010000;
    localparam [6:0] BLANK = 7'b1111111, MINUS = 7'b0111111;
    localparam [27:0] POS_ZERO = {BLANK, ZERO, ZERO, ZERO};
    localparam [27:0] POS_ONE = {BLANK, ONE, ZERO, ZERO};
    localparam [27:0] NEG_ONE = {MINUS, ONE, ZERO, ZERO};
    localparam [27:0] POS_71 = {BLANK, ZERO, SEVEN, ONE};
    localparam [27:0] NEG_71 = {MINUS, ZERO, SEVEN, ONE};
    // At -45 degrees the raw Q14 magnitude is 0x2d41, or 0.707092 rounded.
    localparam [55:0] PRECISE_71 = {BLANK, ZERO, SEVEN, ZERO, SEVEN, ZERO, NINE, TWO};
    localparam [55:0] PRECISE_NEG_71 = {MINUS, PRECISE_71[48:0]};
    localparam [55:0] PRECISE_ONE = {BLANK, ONE, ZERO, ZERO, ZERO, ZERO, ZERO, ZERO};
    localparam [55:0] PRECISE_NEG_ONE = {MINUS, PRECISE_ONE[48:0]};
    reg clk = 0;
    reg [15:0] sw = 0;
    reg btnC = 0, btnU = 0, btnD = 0, btnL = 0, btnR = 0, uart_rx = 1;
    wire [6:0] seg;
    wire [7:0] an;
    wire dp;
    integer requests = 0;

    cordic_nexys4 #(.DEBOUNCE_CYCLES(4), .DIGIT_CYCLES(6), .UART_BIT_CYCLES(UART_BIT_CYCLES)) dut (
        .clk(clk), .sw(sw), .btnC(btnC), .btnU(btnU), .btnD(btnD), .btnL(btnL), .btnR(btnR),
        .uart_rx(uart_rx), .seg(seg), .an(an), .dp(dp)
    );

    always #5 clk = !clk;
    always @(posedge clk)
        if (!dut.rst && dut.request_valid && dut.core_ready)
            requests = requests + 1;

    task expect_display;
        input [55:0] expected;
        input [7:0] decimal_points;
        reg [7:0] seen;
        integer cycle, digit;
        begin
            repeat (55) @(negedge clk);
            seen = 0;
            for (cycle = 0; cycle < 60; cycle = cycle + 1) begin
                @(negedge clk);
                if (an !== 8'hFF && (~an & (~an - 8'd1)) !== 8'd0)
                    $fatal(1, "More than one digit active: %h", an);
                for (digit = 0; digit < 8; digit = digit + 1) begin
                    if (!an[digit]) begin
                        seen[digit] = 1;
                        if (seg !== expected[digit*7 +: 7] || dp !== !decimal_points[digit])
                            $fatal(1, "Bad display at digit %0d: seg=%b dp=%b", digit, seg, dp);
                    end
                end
            end
            if (seen !== 8'hFF)
                $fatal(1, "Display did not scan all eight positions: %b", seen);
        end
    endtask

    task send_byte;
        input [7:0] data;
        integer bit_index;
        begin
            uart_rx = 0;
            repeat (UART_BIT_CYCLES) @(negedge clk);
            for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1) begin
                uart_rx = data[bit_index];
                repeat (UART_BIT_CYCLES) @(negedge clk);
            end
            uart_rx = 1;
            repeat (UART_BIT_CYCLES) @(negedge clk);
        end
    endtask

    task send_line;
        input [31:0] digits;
        begin
            send_byte(digits[31:24]);
            send_byte(digits[23:16]);
            send_byte(digits[15:8]);
            send_byte(digits[7:0]);
            send_byte(8'h0A);
        end
    endtask

    task capture;
        input [15:0] angle_code;
        begin
            sw = angle_code;
            btnD = 1;
            repeat (2) @(negedge clk);
            btnD = 0;
            repeat (8) @(negedge clk);
            btnD = 1;
            repeat (35) @(negedge clk);
            btnD = 0;
            repeat (8) @(negedge clk);
        end
    endtask

    task select_mode;
        input [2:0] buttons;
        begin
            {btnL, btnC, btnR} = buttons;
            repeat (20) @(negedge clk);
            {btnL, btnC, btnR} = 0;
            repeat (8) @(negedge clk);
        end
    endtask

    initial begin
        #1;
        if (an !== 8'hFF || seg !== 7'h7F)
            $fatal(1, "Display outputs must start blank before the first clock");
        repeat (2) @(negedge clk);
        if (dut.rst !== 1'b1)
            $fatal(1, "Power-on reset released too early");
        repeat (6) @(negedge clk);
        if (an !== 8'hFF) $fatal(1, "Display should be blank at power-up");

        capture(16'h0000);
        if (requests != 1) $fatal(1, "Capture bounced or repeated");
        expect_display({POS_ZERO, POS_ONE}, 8'h44);
        select_mode(3'b001);
        expect_display(PRECISE_ONE, 8'h40);

        capture(16'h4000);
        if (requests != 2) $fatal(1, "Expected a second accepted angle");
        select_mode(3'b100);
        expect_display(PRECISE_ONE, 8'h40);
        select_mode(3'b010);
        expect_display({POS_ONE, POS_ZERO}, 8'h44);
        capture(16'h8000);
        expect_display({POS_ZERO, NEG_ONE}, 8'h44);
        select_mode(3'b001);
        expect_display(PRECISE_NEG_ONE, 8'h40);
        capture(16'hE000);
        expect_display(PRECISE_71, 8'h40);
        btnU = 1;
        repeat (12) @(negedge clk);
        if (an !== 8'hFF) $fatal(1, "Reset should clear the display");
        btnU = 0;
        repeat (12) @(negedge clk);
        capture(16'h0000);
        expect_display({POS_ZERO, POS_ONE}, 8'h44);
        if (requests != 5) $fatal(1, "Unexpected request count %0d", requests);

        send_line("Q000");
        expect_display({POS_ZERO, POS_ONE}, 8'h44);
        if (requests != 5) $fatal(1, "Malformed UART line was accepted");

        send_line("4000");
        expect_display({POS_ONE, POS_ZERO}, 8'h44);
        select_mode(3'b100);
        send_line("e000");
        expect_display(PRECISE_NEG_71, 8'h40);
        select_mode(3'b010);
        expect_display({NEG_71, POS_71}, 8'h44);
        if (requests != 7) $fatal(1, "Unexpected request count %0d after UART", requests);

        $display("PASS: Nexys 4 button and UART capture, reset and all three decimal display modes");
        $finish;
    end
endmodule
