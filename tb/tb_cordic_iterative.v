`timescale 1ns/1ps

module tb_cordic_iterative;
    parameter integer ITERATIONS = 16;
    localparam integer LATENCY = ITERATIONS + 1;
    localparam integer VECTOR_COUNT = 65536;

    reg clk = 1'b0;
    reg rst = 1'b1;
    reg signed [15:0] angle = 16'sd0;
    reg in_valid = 1'b0;
    wire in_ready, out_valid;
    wire signed [15:0] cos_out, sin_out;

    reg [47:0] vectors [0:VECTOR_COUNT-1];
    reg [8*256-1:0] vector_path;
    reg pending = 1'b0;
    reg accepted;
    reg [15:0] accepted_angle, pending_angle;
    reg result_due;
    integer cycle = 0;
    integer accepted_cycle;
    integer checked = 0;
    integer stalls = 0;
    integer index;

    cordic_iterative #(.ITERATIONS(ITERATIONS)) dut (
        .clk(clk), .rst(rst), .angle(angle), .in_valid(in_valid), .in_ready(in_ready),
        .out_valid(out_valid), .cos_out(cos_out), .sin_out(sin_out)
    );

    always #5 clk = !clk;

    task send_angle;
        input [15:0] code;
        begin
            @(negedge clk);
            in_valid = 1'b1;
            angle = code;
            @(posedge clk);
            while (in_ready !== 1'b1)
                @(posedge clk);
        end
    endtask

    always @(posedge clk) begin
        cycle = cycle + 1;
        accepted = !rst && in_valid && in_ready;
        accepted_angle = angle;
        if (!rst && in_valid && !in_ready)
            stalls = stalls + 1;
        #1;
        if (rst) begin
            if (out_valid !== 1'b0 || in_ready !== 1'b1)
                $fatal(1, "Reset did not clear output validity and release the core");
            pending = 1'b0;
        end else begin
            result_due = pending && cycle == accepted_cycle + LATENCY;
            if (out_valid !== result_due)
                $fatal(1, "Cycle %0d: out_valid=%b, expected %b", cycle, out_valid, result_due);
            if (result_due) begin
                if (in_valid && !accepted)
                    $fatal(1, "Core did not accept the next angle on the output edge");
                if ({pending_angle, cos_out, sin_out} !== vectors[pending_angle])
                    $fatal(1, "Angle %h: got %h %h, expected word %h",
                           pending_angle, cos_out, sin_out, vectors[pending_angle]);
                checked = checked + 1;
                pending = 1'b0;
            end
            if (accepted) begin
                if (pending)
                    $fatal(1, "Accepted angle %h before prior result was due", accepted_angle);
                accepted_cycle = cycle;
                pending_angle = accepted_angle;
                pending = 1'b1;
            end
        end
    end

    initial begin
        if (!$value$plusargs("VECTORS=%s", vector_path))
            vector_path = "tests/vectors/cordic_iter16.mem";
        $readmemh(vector_path, vectors);
        repeat (2) @(negedge clk);
        rst = 1'b0;

        // Reset with a request in flight, then leave a gap to detect stale output.
        send_angle(16'h4000);
        @(negedge clk);
        rst = 1'b1;
        in_valid = 1'b0;
        @(negedge clk);
        rst = 1'b0;
        repeat (LATENCY + 1) @(negedge clk);
        if (checked != 0)
            $fatal(1, "The reset transaction produced an output");

        // Keep valid asserted across stalls and hold each next angle until ready.
        for (index = 0; index < VECTOR_COUNT; index = index + 1)
            send_angle(index[15:0]);
        @(negedge clk);
        in_valid = 1'b0;
        repeat (LATENCY + 2) @(negedge clk);
        if (checked != VECTOR_COUNT || stalls == 0)
            $fatal(1, "Expected %0d results and input stalls, got %0d results and %0d stalls",
                   VECTOR_COUNT, checked, stalls);
        $display("PASS: %0d angles, %0d iterations, %0d-cycle latency, %0d input stalls",
                 checked, ITERATIONS, LATENCY, stalls);
        $finish;
    end

    initial begin
        #20000000;
        $fatal(1, "Timed out waiting for the iterative core");
    end
endmodule
