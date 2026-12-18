// ============================================================================
//  uart_tx.v  -  Minimal 8-N-1 UART transmitter
// ----------------------------------------------------------------------------
//  Part of FPGA IC Tester
//  SPDX-License-Identifier: MIT
// ============================================================================
`timescale 1ns / 1ps

module uart_tx #(
    parameter integer CLKS_PER_BIT = 1085      // 125 MHz / 115200 baud
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       send,        // 1-clock pulse, ignored while busy
    input  wire [7:0] data,
    output reg        tx,
    output wire       busy
);
    reg [3:0]  bit_idx;            // 0 = start, 1..8 = data, 9 = stop
    reg [15:0] clk_cnt;
    reg [9:0]  frame;              // {stop, data[7:0], start}
    reg        active;

    assign busy = active;

    always @(posedge clk) begin
        if (rst) begin
            tx      <= 1'b1;
            active  <= 1'b0;
            bit_idx <= 4'd0;
            clk_cnt <= 16'd0;
            frame   <= 10'h3FF;
        end else if (!active) begin
            tx <= 1'b1;
            if (send) begin
                frame   <= {1'b1, data, 1'b0};
                active  <= 1'b1;
                bit_idx <= 4'd0;
                clk_cnt <= 16'd0;
                tx      <= 1'b0;                 // start bit
            end
        end else begin
            if (clk_cnt == CLKS_PER_BIT - 1) begin
                clk_cnt <= 16'd0;
                if (bit_idx == 4'd9) begin
                    active <= 1'b0;              // stop bit finished
                    tx     <= 1'b1;
                end else begin
                    bit_idx <= bit_idx + 4'd1;
                    tx      <= frame[bit_idx + 4'd1];
                end
            end else begin
                clk_cnt <= clk_cnt + 16'd1;
            end
        end
    end
endmodule
