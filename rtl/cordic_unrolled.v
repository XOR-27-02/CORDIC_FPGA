// cordic_unrolled.v
// Fully unrolled CORDIC sin/cos core, circular rotation mode. Combinational.
// N cordic_stage instances in series; stage i rotates by +/- atan(2^-i).
//
// Input : angle, 16-bit signed angle code (full turn = 2^16), already reduced
//         to [-45 deg, 45 deg) by the coarse rotation (separate block).
// Output: cos_out, sin_out, 16-bit signed, 14 fraction bits,
//         rounded to nearest from the internal datapath.
// Datapath: x, y are W bits with W-2 fraction bits; z is ZW bits. The bits
//           beyond the 16-bit interface are guard bits.
// The atan table and K are set for W = ZW = 20.
// Registered version: cordic_unrolled_reg.v.
//
// Author: Said

module cordic_unrolled #(
    parameter N  = 16,        // number of iterations
    parameter W  = 20,        // x/y width (W-2 fraction bits)
    parameter ZW = 20,        // z width
    parameter K  = 159188     // 1/gain = 0.607253 in W-2 fraction bits
) (
    input  wire signed [15:0] angle,
    output wire signed [15:0] cos_out,
    output wire signed [15:0] sin_out
);

    // atan(2^-i) as a 20-bit angle code (full turn = 2^20)
    function integer atan_code(input integer i);
        case (i)
            0:  atan_code = 131072;   // 45.00000 deg
            1:  atan_code = 77376;    // 26.56505 deg
            2:  atan_code = 40884;    // 14.03624 deg
            3:  atan_code = 20753;    //  7.12502 deg
            4:  atan_code = 10417;    //  3.57633 deg
            5:  atan_code = 5213;     //  1.78991 deg
            6:  atan_code = 2607;     //  0.89517 deg
            7:  atan_code = 1304;     //  0.44761 deg
            8:  atan_code = 652;      //  0.22381 deg
            9:  atan_code = 326;      //  0.11191 deg
            10: atan_code = 163;      //  0.05595 deg
            11: atan_code = 81;       //  0.02798 deg
            12: atan_code = 41;       //  0.01399 deg
            13: atan_code = 20;       //  0.00699 deg
            14: atan_code = 10;       //  0.00350 deg
            15: atan_code = 5;        //  0.00175 deg
            default: atan_code = 0;
        endcase
    endfunction

    // Values between stages: index 0 is the initial vector, index N the result.
    wire signed [W-1:0]  x [0:N];
    wire signed [W-1:0]  y [0:N];
    wire signed [ZW-1:0] z [0:N];

    // Initial vector: x = K pre-compensates the CORDIC gain
    assign x[0] = K;
    assign y[0] = 0;
    assign z[0] = {angle, 4'b0000};   // 16-bit code -> 20-bit code (4 guard bits)

    genvar i;
    generate
        for (i = 0; i < N; i = i + 1) begin : stage
            cordic_stage #(.W(W), .ZW(ZW), .I(i), .ATAN(atan_code(i))) u (
                .x_in(x[i]),    .y_in(y[i]),    .z_in(z[i]),
                .x_out(x[i+1]), .y_out(y[i+1]), .z_out(z[i+1])
            );
        end
    endgenerate

    // Output rounding, W-2 -> 14 fraction bits:
    // add half an output LSB, then drop the guard bits (round to nearest).
    localparam integer DROP = W - 16;          // guard bits dropped: 4
    localparam integer HALF = 1 << (DROP - 1); // half an output LSB, in datapath LSBs

    wire signed [W-1:0] cos_sum = x[N] + HALF;
    wire signed [W-1:0] sin_sum = y[N] + HALF;
    assign cos_out = cos_sum[W-1:DROP];
    assign sin_out = sin_sum[W-1:DROP];

endmodule
