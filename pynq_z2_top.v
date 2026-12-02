// ============================================================================
//  pynq_z2_top.v  -  Top level for the TUL PYNQ-Z2 board (Zynq XC7Z020)
// ----------------------------------------------------------------------------
//  Part of FPGA IC Tester
//  SPDX-License-Identifier: MIT
//
//  Controls
//    BTN0  run the test on the selected IC
//    BTN1  select next IC in the library
//    BTN2  select previous IC
//    BTN3  auto-identify the IC in the socket
//
//  Indicators
//    LD0-LD3  selected library slot, binary (see table in README)
//    LD4      blue blinking = testing, green = PASS, red = FAIL / no match
//    LD5      blue heartbeat = design is running
//    UART     one text line per event, 115200 8-N-1, on PMOD JA pin 1
//
//  Socket wiring  (through 470 ohm series resistors - see docs/wiring.md)
//    IC pin n  <->  Arduino header pin AR(n-1)      for n = 1..6 and 8..13
//    IC pin 7  ->  GND,   IC pin 14  ->  3.3 V        (AR6 / AR13 unused)
// ============================================================================
`timescale 1ns / 1ps

module pynq_z2_top #(
    parameter integer SETTLE_CYCLES   = 250,       // 2 us per test vector
    parameter integer DEBOUNCE_CYCLES = 1250000,   // 10 ms
    parameter integer CLKS_PER_BIT    = 1085       // 115200 baud
)(
    input  wire        sysclk,                     // 125 MHz
    input  wire [3:0]  btn,
    output wire [3:0]  led,
    output wire        led4_r, led4_g, led4_b,
    output wire        led5_r, led5_g, led5_b,
    inout  wire [13:0] ar,
    output wire        uart_txd
);
    // ------------------------------------------------------------------
    //  Power-on reset (FPGA registers start at their initial values)
    // ------------------------------------------------------------------
    reg [7:0] por_cnt = 8'd0;
    reg       rst     = 1'b1;
    always @(posedge sysclk) begin
        if (por_cnt != 8'hFF) begin
            por_cnt <= por_cnt + 8'd1;
            rst     <= 1'b1;
        end else begin
            rst     <= 1'b0;
        end
    end

    // ------------------------------------------------------------------
    //  Buttons
    // ------------------------------------------------------------------
    wire [3:0] btn_press;
    genvar b;
    generate
        for (b = 0; b < 4; b = b + 1) begin : g_btn
            debounce #(.STABLE_CYCLES(DEBOUNCE_CYCLES)) u_db (
                .clk     (sysclk),
                .btn_raw (btn[b]),
                .level   (),
                .press   (btn_press[b])
            );
        end
    endgenerate

    wire press_test = btn_press[0];
    wire press_next = btn_press[1];
    wire press_prev = btn_press[2];
    wire press_auto = btn_press[3];

    // ------------------------------------------------------------------
    //  Test engine
    // ------------------------------------------------------------------
    reg  [3:0]  sel_manual;
    wire [14:1] pin_oe, pin_out, pin_in;
    wire        core_busy, core_done, core_pass, core_auto;
    wire [3:0]  core_fail_pin, core_sel;
    wire [19:0] core_part;

    ic_tester_core #(.SETTLE_CYCLES(SETTLE_CYCLES)) u_core (
        .clk          (sysclk),
        .rst          (rst),
        .start        (press_test & ~core_busy),
        .start_auto   (press_auto & ~core_busy),
        .ic_sel       (sel_manual),
        .pin_oe       (pin_oe),
        .pin_out      (pin_out),
        .pin_in       (pin_in),
        .busy         (core_busy),
        .done         (core_done),
        .pass         (core_pass),
        .auto_mode    (core_auto),
        .fail_pin     (core_fail_pin),
        .cur_sel      (core_sel),
        .cur_part_bcd (core_part)
    );

    // Tri-state socket pins: IC pin n <-> ar[n-1]
    genvar n;
    generate
        for (n = 1; n <= 14; n = n + 1) begin : g_pin
            assign ar[n-1]   = pin_oe[n] ? pin_out[n] : 1'bz;
            assign pin_in[n] = ar[n-1];
        end
    endgenerate

    // Library lookup for the manually selected IC (part number + slot count)
    wire [19:0] sel_part;
    wire [4:0]  ic_count;
    ic_library u_sel_lib (
        .ic_sel     (sel_manual),
        .p          (14'd0),
        .drive_mask (),
        .check_mask (),
        .expected   (),
        .part_bcd   (sel_part),
        .valid      (),
        .ic_count   (ic_count)
    );

    // ------------------------------------------------------------------
    //  Selection, results and UART messages
    // ------------------------------------------------------------------
    localparam [2:0] MSG_BANNER = 3'd0, MSG_SELECT = 3'd1, MSG_PASS = 3'd2,
                     MSG_AUTOPASS = 3'd3, MSG_FAIL = 3'd4, MSG_NOMATCH = 3'd5;

    reg        result_valid, result_pass;
    reg        sel_changed, banner_pending;
    reg        rep_send;
    reg [2:0]  rep_msg;
    reg [19:0] rep_part;
    reg [3:0]  rep_pin;
    wire       rep_busy;

    always @(posedge sysclk) begin
        rep_send    <= 1'b0;
        sel_changed <= 1'b0;

        if (rst) begin
            sel_manual     <= 4'd0;
            result_valid   <= 1'b0;
            result_pass    <= 1'b0;
            banner_pending <= 1'b1;
            rep_msg        <= MSG_BANNER;
            rep_part       <= 20'd0;
            rep_pin        <= 4'd0;
        end else begin
            // ---- IC selection (only while idle) ----
            if (!core_busy && press_next) begin
                sel_manual   <= (sel_manual == ic_count - 5'd1) ? 4'd0 : sel_manual + 4'd1;
                sel_changed  <= 1'b1;
                result_valid <= 1'b0;
            end else if (!core_busy && press_prev) begin
                sel_manual   <= (sel_manual == 4'd0) ? ic_count[3:0] - 4'd1 : sel_manual - 4'd1;
                sel_changed  <= 1'b1;
                result_valid <= 1'b0;
            end

            // ---- test finished ----
            if (core_done) begin
                result_valid <= 1'b1;
                result_pass  <= core_pass;
                if (core_pass && core_auto)
                    sel_manual <= core_sel;          // adopt the identified IC
                rep_send <= 1'b1;
                rep_part <= core_part;
                rep_pin  <= core_fail_pin;
                rep_msg  <= core_pass ? (core_auto ? MSG_AUTOPASS : MSG_PASS)
                                      : (core_auto ? MSG_NOMATCH  : MSG_FAIL);
            end else if (sel_changed) begin
                rep_send <= 1'b1;                    // sel_part is now up to date
                rep_part <= sel_part;
                rep_msg  <= MSG_SELECT;
            end else if (banner_pending && !rep_busy) begin
                banner_pending <= 1'b0;
                rep_send <= 1'b1;
                rep_msg  <= MSG_BANNER;
            end
        end
    end

    result_reporter #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_report (
        .clk      (sysclk),
        .rst      (rst),
        .send     (rep_send),
        .msg      (rep_msg),
        .part_bcd (rep_part),
        .pin      (rep_pin),
        .uart_txd (uart_txd),
        .busy     (rep_busy)
    );

    // ------------------------------------------------------------------
    //  LEDs
    // ------------------------------------------------------------------
    reg [26:0] tick = 27'd0;
    always @(posedge sysclk) tick <= tick + 27'd1;

    wire dim   = (tick[3:0] == 4'd0);    // 1/16 brightness - RGB LEDs are very bright
    wire blink = tick[24];               // ~4 Hz

    assign led    = core_busy ? core_sel : sel_manual;

    assign led4_b = dim & core_busy & blink;
    assign led4_g = dim & ~core_busy & result_valid &  result_pass;
    assign led4_r = dim & ~core_busy & result_valid & ~result_pass;

    assign led5_b = dim & tick[26];      // heartbeat
    assign led5_g = 1'b0;
    assign led5_r = 1'b0;

endmodule
