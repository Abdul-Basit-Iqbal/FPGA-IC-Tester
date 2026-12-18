// ============================================================================
//  debounce.v  -  Push-button synchroniser, debouncer and rising-edge pulse
// ----------------------------------------------------------------------------
//  Part of FPGA IC Tester
//  SPDX-License-Identifier: MIT
//
//  `level` follows the button once it has been stable for STABLE_CYCLES clocks;
//  `press` is a single-clock pulse on each new press.
// ============================================================================
`timescale 1ns / 1ps

module debounce #(
    parameter integer STABLE_CYCLES = 1250000   // 10 ms @ 125 MHz
)(
    input  wire clk,
    input  wire btn_raw,
    output reg  level,
    output reg  press
);
    reg        s1 = 1'b0, s2 = 1'b0;
    reg [23:0] cnt = 24'd0;

    initial begin
        level = 1'b0;
        press = 1'b0;
    end

    always @(posedge clk) begin
        s1    <= btn_raw;
        s2    <= s1;
        press <= 1'b0;

        if (s2 == level) begin
            cnt <= 24'd0;
        end else if (cnt == STABLE_CYCLES - 1) begin
            cnt   <= 24'd0;
            level <= s2;
            press <= s2;            // pulse only on press, not on release
        end else begin
            cnt <= cnt + 24'd1;
        end
    end
endmodule
