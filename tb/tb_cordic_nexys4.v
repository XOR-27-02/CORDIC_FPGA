`timescale 1ns/1ps

module tb_cordic_nexys4;
    localparam [6:0] ZERO = 7'b1000000, FOUR = 7'b0011001, C = 7'b1000110;
    reg clk = 0;
    reg [15:0] sw = 0;
    reg btnC = 0, btnU = 0, btnD = 0;
    wire [6:0] seg;
    wire [7:0] an;
    wire dp;
    integer requests = 0;

    cordic_nexys4 #(.DEBOUNCE_CYCLES(4), .DIGIT_CYCLES(6)) dut (
        .clk(clk), .sw(sw), .btnC(btnC), .btnU(btnU), .btnD(btnD),
        .seg(seg), .an(an), .dp(dp)
    );

    always #5 clk = !clk;
    always @(posedge clk)
        if (!dut.rst && dut.request_valid && dut.core_ready)
            requests = requests + 1;

    task expect_display;
        input [6:0] high_digit;
        reg [3:0] seen;
        integer cycle;
        begin
            seen = 0;
            for (cycle = 0; cycle < 30; cycle = cycle + 1) begin
                @(negedge clk);
                if (dp !== 1'b1)
                    $fatal(1, "Decimal point should be off");
                case (an)
                    8'hFF: ;
                    8'hFE: begin seen[0] = 1; if (seg !== ZERO) $fatal(1, "Bad digit 0"); end
                    8'hFD: begin seen[1] = 1; if (seg !== ZERO) $fatal(1, "Bad digit 1"); end
                    8'hFB: begin seen[2] = 1; if (seg !== ZERO) $fatal(1, "Bad digit 2"); end
                    8'hF7: begin seen[3] = 1; if (seg !== high_digit) $fatal(1, "Bad digit 3"); end
                    default: $fatal(1, "Unexpected anode pattern %h", an);
                endcase
            end
            if (seen !== 4'b1111)
                $fatal(1, "Display did not scan all four digits: %b", seen);
        end
    endtask

    task capture;
        input [15:0] angle_code;
        begin
            sw = angle_code;
            btnC = 1;
            repeat (2) @(negedge clk);
            btnC = 0;
            repeat (8) @(negedge clk);
            btnC = 1;
            repeat (35) @(negedge clk);
            btnC = 0;
            repeat (8) @(negedge clk);
        end
    endtask

    task toggle_selection;
        begin
            btnD = 1;
            repeat (20) @(negedge clk);
            btnD = 0;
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
        expect_display(FOUR);
        toggle_selection;
        expect_display(ZERO);

        capture(16'h4000);
        if (requests != 2) $fatal(1, "Expected a second accepted angle");
        expect_display(FOUR);
        toggle_selection;
        expect_display(ZERO);

        capture(16'h8000);
        expect_display(C);
        btnU = 1;
        repeat (12) @(negedge clk);
        if (an !== 8'hFF) $fatal(1, "Reset should clear the display");
        btnU = 0;
        repeat (12) @(negedge clk);
        capture(16'h0000);
        expect_display(FOUR);
        if (requests != 4) $fatal(1, "Unexpected request count %0d", requests);

        $display("PASS: Nexys 4 capture, debounce, selection, reset and active-low hex display");
        $finish;
    end
endmodule
