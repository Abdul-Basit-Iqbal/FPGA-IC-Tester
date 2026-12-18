// ============================================================================
//  ic_tester_core.v  -  Board-independent test engine
// ----------------------------------------------------------------------------
//  Part of FPGA IC Tester
//  SPDX-License-Identifier: MIT
//
//  Exhaustive functional test of a 14-pin combinational IC:
//    * walks a 12-bit counter through all 4096 combinations of the 12 signal
//      pins (pins 1-6 and 8-13); only the pins the library marks as IC inputs
//      are actually driven, the rest are left high-impedance
//    * after each vector waits SETTLE_CYCLES clocks, then compares every
//      checked IC output with the library's expected value
//    * stops at the FIRST mismatch (keeps any pin contention short) and
//      reports the lowest-numbered failing pin
//
//  Two modes
//    start      : test the IC in library slot `ic_sel`
//    start_auto : auto-identify - try every library slot in order and report
//                 the first one that passes completely
//
//  The socket is only driven while a test is running; when idle, all pins are
//  released (high-impedance).
// ============================================================================
`timescale 1ns / 1ps

module ic_tester_core #(
    // Clocks to wait after applying each vector before sampling the outputs.
    // Must be >= 4 (output register + 2-flop synchroniser + margin).
    // 250 @ 125 MHz = 2 us per vector  ->  4096 vectors = ~8 ms per IC.
    parameter integer SETTLE_CYCLES = 250
)(
    input  wire        clk,
    input  wire        rst,             // synchronous, active high

    input  wire        start,           // 1-clock pulse
    input  wire        start_auto,      // 1-clock pulse
    input  wire [3:0]  ic_sel,

    // ---- socket interface: bit n = IC pin n -------------------------------
    output reg  [14:1] pin_oe,          // 1 = FPGA drives this pin
    output reg  [14:1] pin_out,         // level to drive
    input  wire [14:1] pin_in,          // level read back (asynchronous)

    // ---- results -----------------------------------------------------------
    output reg         busy,
    output reg         done,            // 1-clock pulse when a test finishes
    output reg         pass,            // valid when done=1 (and held after)
    output reg         auto_mode,       // the finished test was auto-identify
    output reg  [3:0]  fail_pin,        // first failing pin 1..14, 0 = none
    output wire [3:0]  cur_sel,         // slot being tested / last tested
    output wire [19:0] cur_part_bcd     // part number of cur_sel
);

    // ---------------------------------------------------------------------
    //  State
    // ---------------------------------------------------------------------
    localparam [1:0] S_IDLE   = 2'd0,
                     S_SETTLE = 2'd1,
                     S_CHECK  = 2'd2,
                     S_DONE   = 2'd3;

    reg [1:0]  state;
    reg [3:0]  sel;
    reg [11:0] vec;          // 12 signal pins -> 4096 combinations
    reg [15:0] wait_cnt;

    assign cur_sel = sel;

    // Spread the 12-bit counter over pins 1-6 and 8-13 (7 and 14 are power).
    //            pin14  pins13..8   pin7  pins6..1
    wire [14:1] vector = {1'b0, vec[11:6], 1'b0, vec[5:0]};

    // ---------------------------------------------------------------------
    //  Golden model for the selected IC
    // ---------------------------------------------------------------------
    wire [14:1] drive_mask, check_mask, expected;
    wire        lib_valid;
    wire [4:0]  lib_count;

    ic_library u_lib (
        .ic_sel     (sel),
        .p          (vector & drive_mask),
        .drive_mask (drive_mask),
        .check_mask (check_mask),
        .expected   (expected),
        .part_bcd   (cur_part_bcd),
        .valid      (lib_valid),
        .ic_count   (lib_count)
    );

    // ---------------------------------------------------------------------
    //  Two-flop synchroniser on the asynchronous IC outputs
    // ---------------------------------------------------------------------
    reg [14:1] sync1, sync2;
    always @(posedge clk) begin
        sync1 <= pin_in;
        sync2 <= sync1;
    end

    wire [14:1] diff     = (sync2 ^ expected) & check_mask;
    wire        mismatch = |diff;

    // lowest-numbered pin that mismatched
    function [3:0] first_set;
        input [14:1] d;
        integer i;
        begin
            first_set = 4'd0;
            for (i = 14; i >= 1; i = i - 1)
                if (d[i]) first_set = i[3:0];
        end
    endfunction

    // ---------------------------------------------------------------------
    //  Registered pin drivers (clean, glitch-free outputs)
    // ---------------------------------------------------------------------
    wire testing = (state == S_SETTLE) || (state == S_CHECK);

    always @(posedge clk) begin
        if (rst) begin
            pin_oe  <= 14'd0;
            pin_out <= 14'd0;
        end else begin
            pin_oe  <= testing ? drive_mask : 14'd0;
            pin_out <= testing ? (vector & drive_mask) : 14'd0;
        end
    end

    // ---------------------------------------------------------------------
    //  Control FSM
    // ---------------------------------------------------------------------
    always @(posedge clk) begin
        done <= 1'b0;

        if (rst) begin
            state     <= S_IDLE;
            sel       <= 4'd0;
            vec       <= 12'd0;
            wait_cnt  <= 16'd0;
            busy      <= 1'b0;
            pass      <= 1'b0;
            auto_mode <= 1'b0;
            fail_pin  <= 4'd0;
        end else begin
            case (state)
                // ---------------------------------------------------------
                S_IDLE: begin
                    if (start_auto || start) begin
                        sel       <= start_auto ? 4'd0 : ic_sel;
                        auto_mode <= start_auto;
                        vec       <= 12'd0;
                        wait_cnt  <= 16'd0;
                        busy      <= 1'b1;
                        pass      <= 1'b0;
                        fail_pin  <= 4'd0;
                        state     <= S_SETTLE;
                    end
                end
                // ---------------------------------------------------------
                S_SETTLE: begin
                    if (wait_cnt == SETTLE_CYCLES - 1) begin
                        wait_cnt <= 16'd0;
                        state    <= S_CHECK;
                    end else begin
                        wait_cnt <= wait_cnt + 16'd1;
                    end
                end
                // ---------------------------------------------------------
                S_CHECK: begin
                    if (!lib_valid || mismatch) begin
                        if (auto_mode && sel != 4'd15) begin
                            // wrong guess - try the next library slot
                            sel   <= sel + 4'd1;
                            vec   <= 12'd0;
                            state <= S_SETTLE;
                        end else begin
                            // manual FAIL, or auto mode found nothing
                            pass     <= 1'b0;
                            fail_pin <= (auto_mode || !lib_valid) ? 4'd0 : first_set(diff);
                            state    <= S_DONE;
                        end
                    end else if (vec == 12'hFFF) begin
                        pass  <= 1'b1;            // every vector matched
                        state <= S_DONE;
                    end else begin
                        vec   <= vec + 12'd1;
                        state <= S_SETTLE;
                    end
                end
                // ---------------------------------------------------------
                S_DONE: begin
                    busy  <= 1'b0;
                    done  <= 1'b1;
                    state <= S_IDLE;
                end
            endcase
        end
    end

endmodule
