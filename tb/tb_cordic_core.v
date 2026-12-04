// tb_cordic_core.v
// Self-checking testbench for the full-circle CORDIC cores (shared interface,
// brief v1.1). Compares every result bit for bit with the shared Python
// model's vectors (model/cordic.py -> tests/vectors/cordic_iter<N>.mem,
// one {angle, cos_out, sin_out} word per input code).
//
// Test phases:
//   1. all 65,536 codes, continuously offered and accepted as the core becomes ready
//   2. 20,000 seeded random codes with random gaps in in_valid
//   3. cardinal angles and the codes around each reduction boundary
//   4. reset with work in flight: results of inputs accepted before the reset
//      must never come out; inputs after it must
// Checks: bit-exact results, input order, constant latency equal to LAT,
// no result without an accepted input, every accepted input answered.
//
// Build and run (from cordic/), for example:
//   iverilog -I rtl -DDUT=cordic_pipelined -Ptb_cordic_core.ITER=16 -Ptb_cordic_core.LAT=17
//            -o tb/sim.vvp tb/tb_cordic_core.v rtl/*.v
//   vvp tb/sim.vvp +VECTORS=tests/vectors/cordic_iter16.mem
// run_tests.ps1 runs every core at ITERATIONS = 1, 8 and 16.
//
// Author: Said

`timescale 1ns/1ps

`ifndef DUT
`define DUT cordic_pipelined
`endif

module tb_cordic_core;

    parameter integer ITER = 16;   // ITERATIONS of the core under test
    parameter integer LAT  = 17;   // expected latency in cycles (brief's counting)
    parameter integer SEED = 1;    // seed for the random phase

    reg                clk = 0, rst = 1, in_valid = 0;
    reg  signed [15:0] angle = 0;
    wire               in_ready, out_valid;
    wire signed [15:0] cos_out, sin_out;

    `DUT #(.ITERATIONS(ITER)) dut (
        .clk(clk), .rst(rst), .angle(angle), .in_valid(in_valid),
        .in_ready(in_ready), .out_valid(out_valid),
        .cos_out(cos_out), .sin_out(sin_out)
    );

    always #5 clk = ~clk;   // 100 MHz

    // Expected {angle, cos_out, sin_out}, indexed by the input code read as unsigned
    reg [47:0]      expected [0:65535];
    reg [8*256-1:0] vecfile;

    // Scoreboard: accepted inputs still waiting for their result, oldest first
    reg     [15:0] sb_code [0:63];
    integer        sb_edge [0:63];
    integer head, tail;

    integer edge_n, n_acc, n_res, n_drop, n_bad, n_lat, n_extra, n_x;
    integer lat, lat_min, lat_max, seed, i, b;
    integer previous_edge, interval, min_interval, max_interval, interval_count;
    reg     [15:0] code;

    // Monitor, on each rising edge: count it, and record an accepted input
    // (or, on a reset edge, drop everything still in flight).
    always @(posedge clk) begin
        edge_n = edge_n + 1;
        if (rst) begin
            n_drop = n_drop + (tail - head);
            head   = tail;
        end else if (in_valid === 1'b1 && in_ready === 1'b1) begin
            sb_code[tail % 64] = angle;
            sb_edge[tail % 64] = edge_n;
            tail  = tail + 1;
            // Measure consecutive accepted inputs during the exhaustive phase.
            if (n_acc > 0 && n_acc < 65536) begin
                interval = edge_n - previous_edge;
                if (interval < min_interval) min_interval = interval;
                if (interval > max_interval) max_interval = interval;
                interval_count = interval_count + 1;
            end
            previous_edge = edge_n;
            n_acc = n_acc + 1;
            if (tail - head > 64) begin
                $display("ERROR: more than 64 results outstanding");
                $finish;
            end
        end
    end

    // Checker, on each falling edge: check what the last rising edge produced.
    always @(negedge clk) begin
        if (edge_n > 0 && out_valid !== 1'b0 && out_valid !== 1'b1)
            n_x = n_x + 1;
        if (out_valid === 1'b1) begin
            if (head == tail) begin
                n_extra = n_extra + 1;
                if (n_extra <= 5)
                    $display("FAIL: result with no accepted input, edge %0d", edge_n);
            end else begin
                code = sb_code[head % 64];
                lat  = edge_n - sb_edge[head % 64];
                head = head + 1;
                n_res = n_res + 1;
                if (lat < lat_min) lat_min = lat;
                if (lat > lat_max) lat_max = lat;
                if (lat != LAT) begin
                    n_lat = n_lat + 1;
                    if (n_lat <= 5)
                        $display("FAIL: code %h latency %0d, want %0d", code, lat, LAT);
                end
                if ({code, cos_out, sin_out} !== expected[code]) begin
                    n_bad = n_bad + 1;
                    if (n_bad <= 5)
                        $display("FAIL: code %h got cos %h sin %h, want word %h", code,
                                 cos_out, sin_out, expected[code]);
                end
            end
        end
    end

    // Driver. Inputs change on the falling edge. send() holds in_valid and the
    // angle until a rising edge accepts them (in_ready = 1, no reset).
    task send(input [15:0] c);
        begin
            angle = c;
            in_valid = 1'b1;
            @(posedge clk);
            while (in_ready !== 1'b1 || rst) @(posedge clk);
            @(negedge clk);
            in_valid = 1'b0;
            angle = 16'bx;          // data is unspecified while in_valid = 0
        end
    endtask

    task idle(input integer n);
        begin
            in_valid = 1'b0;
            repeat (n) @(negedge clk);
        end
    endtask

    initial begin
        if (!$value$plusargs("VECTORS=%s", vecfile)) begin
            $display("ERROR: give the vector file, +VECTORS=tests/vectors/cordic_iterN.mem");
            $finish;
        end
        $readmemh(vecfile, expected);

        head = 0; tail = 0; edge_n = 0;
        n_acc = 0; n_res = 0; n_drop = 0; n_bad = 0; n_lat = 0; n_extra = 0; n_x = 0;
        lat_min = 1 << 30; lat_max = -1; seed = SEED;

        previous_edge = 0; min_interval = 1 << 30; max_interval = 0; interval_count = 0;
        repeat (3) @(negedge clk);
        rst = 0;

        // 1. Every code, back to back
        for (i = 0; i < 65536; i = i + 1) send(i);
        idle(LAT + 5);

        // 2. Random codes, random gaps of 0 to 3 idle clocks
        for (i = 0; i < 20000; i = i + 1) begin
            send($random(seed));
            if ($random(seed) & 1) idle({$random(seed)} % 4);
        end
        idle(LAT + 5);

        // 3. Cardinal angles (0, 90, -180, -90 deg) and the reduction
        //    boundaries (45, 135, -135, -45 deg), each with its neighbours
        for (i = 0; i < 8; i = i + 1) begin
            case (i)
                0: b = 16'h0000;  1: b = 16'h4000;  2: b = 16'h8000;  3: b = 16'hC000;
                4: b = 16'h2000;  5: b = 16'h6000;  6: b = 16'hA000;  default: b = 16'hE000;
            endcase
            send(b - 1); send(b); send(b + 1);
        end
        idle(LAT + 5);

        // 4. Reset with work in flight, then new work after it
        for (i = 0; i < 10; i = i + 1) send($random(seed));
        rst = 1; in_valid = 1; angle = 16'h1234;   // must not be accepted
        @(negedge clk);
        rst = 0; in_valid = 0;
        for (i = 0; i < 10; i = i + 1) send($random(seed));
        idle(LAT + 5);

        $display("  continuous acceptance: %0d gaps, %0d..%0d cycles",
                 interval_count, min_interval, max_interval);
        if (interval_count != 65535 || min_interval != max_interval)
            $fatal(1, "Unexpected acceptance interval during the exhaustive sweep");
        $display("%m: ITERATIONS=%0d, accepted %0d, results %0d, dropped by reset %0d",
                 ITER, n_acc, n_res, n_drop);
        $display("  wrong values %0d, wrong latency %0d (seen %0d..%0d, want %0d), extra results %0d, X on out_valid %0d, unanswered %0d",
                 n_bad, n_lat, lat_min, lat_max, LAT, n_extra, n_x, tail - head);
        if (n_bad == 0 && n_lat == 0 && n_extra == 0 && n_x == 0 && head == tail
            && n_res + n_drop == n_acc && n_drop > 0)
            $display("  PASS");
        else
            $display("  FAIL");
        $finish;
    end

endmodule
