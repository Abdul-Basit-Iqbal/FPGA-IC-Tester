// ============================================================================
//  result_reporter.v  -  Sends one human-readable text line per event over UART
// ----------------------------------------------------------------------------
//  Part of FPGA IC Tester
//  SPDX-License-Identifier: MIT
//
//  Every line is exactly 24 characters + CR LF, e.g.
//      "FPGA IC Tester v0.1     "
//      "Selected : 7408         "
//      "IC 7408  : PASS         "
//      "IC 7408  : PASS (auto)  "
//      "IC 7408  : FAIL, pin 06 "
//      "AUTO     : no match     "
//  A request that arrives while a line is still being sent is ignored.
// ============================================================================
`timescale 1ns / 1ps

module result_reporter #(
    parameter integer CLKS_PER_BIT = 1085      // 125 MHz / 115200 baud
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        send,          // 1-clock pulse
    input  wire [2:0]  msg,           // one of the MSG_* codes below
    input  wire [19:0] part_bcd,      // e.g. 20'h07408 or 20'h74125
    input  wire [3:0]  pin,           // failing pin for MSG_FAIL
    output wire        uart_txd,
    output wire        busy
);
    localparam [2:0] MSG_BANNER   = 3'd0,
                     MSG_SELECT   = 3'd1,
                     MSG_PASS     = 3'd2,
                     MSG_AUTOPASS = 3'd3,
                     MSG_FAIL     = 3'd4,
                     MSG_NOMATCH  = 3'd5;

    localparam integer LINE_CHARS = 26;          // 24 text + CR + LF

    // ---- build the text line ----------------------------------------------
    function [7:0] dig;                          // BCD digit -> ASCII
        input [3:0] d;
        dig = {4'h3, d};
    endfunction

    // 5 characters, left aligned: "7408 " or "74125"
    wire [39:0] part_txt = (part_bcd[19:16] == 4'd0)
        ? {dig(part_bcd[15:12]), dig(part_bcd[11:8]), dig(part_bcd[7:4]), dig(part_bcd[3:0]), " "}
        : {dig(part_bcd[19:16]), dig(part_bcd[15:12]), dig(part_bcd[11:8]), dig(part_bcd[7:4]), dig(part_bcd[3:0])};

    wire [3:0]  pin_ones = (pin >= 4'd10) ? pin - 4'd10 : pin;
    wire [15:0] pin_txt  = {((pin >= 4'd10) ? "1" : "0"), dig(pin_ones)};

    reg [191:0] line;                            // 24 characters
    always @* begin
        case (msg)
            MSG_SELECT:   line = {"Selected : ", part_txt, "        "};
            MSG_PASS:     line = {"IC ", part_txt, " : ", "PASS         "};
            MSG_AUTOPASS: line = {"IC ", part_txt, " : ", "PASS (auto)  "};
            MSG_FAIL:     line = {"IC ", part_txt, " : ", "FAIL, pin ", pin_txt, " "};
            MSG_NOMATCH:  line = {"AUTO     : ", "no match     "};
            default:      line = "FPGA IC Tester v0.1     ";
        endcase
    end

    // ---- shift the line out one character at a time -------------------------
    localparam [1:0] R_IDLE = 2'd0, R_NEXT = 2'd1, R_WAIT1 = 2'd2, R_WAIT2 = 2'd3;

    reg [1:0]   state;
    reg [207:0] buffer;
    reg [4:0]   chars_left;
    reg         tx_send;
    reg [7:0]   tx_data;
    wire        tx_busy;

    assign busy = (state != R_IDLE);

    always @(posedge clk) begin
        tx_send <= 1'b0;
        if (rst) begin
            state      <= R_IDLE;
            chars_left <= 5'd0;
            buffer     <= 208'd0;
            tx_data    <= 8'd0;
        end else begin
            case (state)
                R_IDLE: if (send) begin
                    buffer     <= {line, 8'h0D, 8'h0A};
                    chars_left <= LINE_CHARS;
                    state      <= R_NEXT;
                end
                R_NEXT: if (chars_left == 5'd0) begin
                    state <= R_IDLE;
                end else begin
                    tx_data    <= buffer[207:200];
                    tx_send    <= 1'b1;
                    buffer     <= {buffer[199:0], 8'h00};
                    chars_left <= chars_left - 5'd1;
                    state      <= R_WAIT1;
                end
                R_WAIT1: state <= R_WAIT2;            // UART picks up the byte
                R_WAIT2: if (!tx_busy) state <= R_NEXT;
            endcase
        end
    end

    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_tx (
        .clk  (clk),
        .rst  (rst),
        .send (tx_send),
        .data (tx_data),
        .tx   (uart_txd),
        .busy (tx_busy)
    );
endmodule
