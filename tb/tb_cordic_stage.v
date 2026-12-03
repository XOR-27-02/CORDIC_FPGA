// tb_cordic_stage.v
// Self-checking testbench for cordic_stage, set up as iteration 1
// (I = 1, ATAN = atan(0.5) = 77376). Two directed cases with expected values
// worked out from the stage equations. Prints only failures, then "stage checked".
//
// Author: Said

`timescale 1ns/1ps

module tb_cordic_stage;

    reg  signed [19:0] x_in, y_in, z_in;
    wire signed [19:0] x_out, y_out, z_out;

    cordic_stage #(.I(1), .ATAN(77376)) dut (
        .x_in(x_in),   .y_in(y_in),   .z_in(z_in),
        .x_out(x_out), .y_out(y_out), .z_out(z_out)
    );

    initial begin
        // Case 1: iteration 1 of the +30 deg rotation.
        // Input = output of iteration 0: x = y ~ K, z = 30 deg - 45 deg < 0, so rotate clockwise.
        x_in = 159189; y_in = 159189; z_in = -43691;
        #1;
        if (x_out !== 238783) $display("FAIL case 1 x: got %0d, want 238783", x_out);
        if (y_out !== 79595)  $display("FAIL case 1 y: got %0d, want 79595",  y_out);
        if (z_out !== 33685)  $display("FAIL case 1 z: got %0d, want 33685",  z_out);

        // Case 2: iteration 1 of the -30 deg rotation.
        // y < 0 checks the arithmetic shift (rounds toward -inf); z > 0, so rotate counterclockwise.
        x_in = 159189; y_in = -159189; z_in = 43691;
        #1;
        if (x_out !== 238784)  $display("FAIL case 2 x: got %0d, want 238784",  x_out);
        if (y_out !== -79595)  $display("FAIL case 2 y: got %0d, want -79595",  y_out);
        if (z_out !== -33685)  $display("FAIL case 2 z: got %0d, want -33685",  z_out);

        $display("stage checked");
        $finish;
    end

endmodule
