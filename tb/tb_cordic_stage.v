`timescale 1ns/1ps            // time unit: #1 means 1 ns

module tb_cordic_stage;       // a testbench has no ports

    // Part 1: one signal for each port of cordic_stage (20 bits, signed)
    reg  signed [19:0] x_in, y_in, z_in;     // the testbench sets them: reg
    wire signed [19:0] x_out, y_out, z_out;  // the stage drives them: wire

    // Part 2: one copy of the stage, set up as row 1 of the table (i = 1, a_1)
    cordic_stage #(.I(1), .ATAN(77376)) dut (
        .x_in(x_in),   .y_in(y_in),   .z_in(z_in),
        .x_out(x_out), .y_out(y_out), .z_out(z_out)
    );

    // Part 3: the script
    initial begin
        // Case 1: row 1 of the 30 deg example (z < 0, so d = -1)
        x_in = 159189; y_in = 159189; z_in = -43691;
        #1;
        if (x_out !== 238783) $display("FAIL case 1 x: got %0d, want 238783", x_out);
        if (y_out !== 79595)  $display("FAIL case 1 y: got %0d, want 79595",  y_out);
        if (z_out !== 33685)  $display("FAIL case 1 z: got %0d, want 33685",  z_out);

        // Case 2: row 1 of the -30 deg example (y < 0, so >>> matters; z > 0, so d = +1)
        x_in = 159189; y_in = -159189; z_in = 43691;
        #1;
        if (x_out !== 238784)  $display("FAIL case 2 x: got %0d, want 238784",  x_out);
        if (y_out !== -79595)  $display("FAIL case 2 y: got %0d, want -79595",  y_out);
        if (z_out !== -33685)  $display("FAIL case 2 z: got %0d, want -33685",  z_out);

        $display("stage checked");
        $finish;
    end

endmodule
