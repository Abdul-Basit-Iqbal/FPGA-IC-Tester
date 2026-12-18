// ============================================================================
//  ic_library.v  -  Truth-table "golden models" of the ICs the tester knows
// ----------------------------------------------------------------------------
//  Part of FPGA IC Tester
//  SPDX-License-Identifier: MIT
//
//  Everything that describes a particular chip lives in THIS file, so adding a
//  new IC never requires touching the test engine.
//
//  Pin numbering convention (used everywhere in this project):
//      bit n of a [14:1] vector  ==  physical pin n of the 14-pin DIP package
//      Pin 7 = GND and pin 14 = VCC are powered from the board, never driven.
//
//  For the selected IC this module reports:
//      drive_mask : pins that are IC *inputs*  -> the tester drives them
//      check_mask : pins that are IC *outputs* and must be checked for the
//                   vector currently applied (lets tri-state outputs be skipped)
//      expected   : the correct logic level on every checked pin, computed from
//                   the input levels in `p`
//      part_bcd   : part number as five BCD digits (e.g. 0_7_4_0_0 = "7400")
//      valid      : 1 if `ic_sel` is a populated library slot
//
//  HOW TO ADD A NEW IC  (combinational 14-pin parts)
//      1. Pick the next free index and bump IC_COUNT.
//      2. Add a `case` entry: set drive_mask, check_mask, part_bcd and write
//         the expected output equations using the datasheet pin numbers.
//      3. Add a behavioural model in sim/ic_models.v and run the simulation.
// ============================================================================
`timescale 1ns / 1ps

module ic_library (
    input  wire [3:0]  ic_sel,
    input  wire [14:1] p,           // logic levels currently applied to the IC
    output reg  [14:1] drive_mask,
    output reg  [14:1] check_mask,
    output reg  [14:1] expected,
    output reg  [19:0] part_bcd,
    output reg         valid,
    output wire [4:0]  ic_count     // number of populated slots (0..IC_COUNT-1)
);

    localparam [4:0] IC_COUNT = 5'd14;
    assign ic_count = IC_COUNT;

    // ---- helper: one-hot mask for a physical pin number --------------------
    `define PIN(n) (14'd1 << ((n) - 1))

    // ---- pin-out families shared by several parts --------------------------
    // Quad 2-input gate (7400, 7408, 7432, 7486):
    //   1A=1 1B=2 1Y=3 | 2A=4 2B=5 2Y=6 | 3Y=8 3A=9 3B=10 | 4Y=11 4A=12 4B=13
    localparam [14:1] QUAD2_IN  = `PIN(1)|`PIN(2)|`PIN(4)|`PIN(5)|`PIN(9)|`PIN(10)|`PIN(12)|`PIN(13);
    localparam [14:1] QUAD2_OUT = `PIN(3)|`PIN(6)|`PIN(8)|`PIN(11);

    // Quad 2-input NOR (7402) - outputs are on the "A" side:
    //   1Y=1 1A=2 1B=3 | 2Y=4 2A=5 2B=6 | 3A=8 3B=9 3Y=10 | 4A=11 4B=12 4Y=13
    localparam [14:1] NOR2_IN   = `PIN(2)|`PIN(3)|`PIN(5)|`PIN(6)|`PIN(8)|`PIN(9)|`PIN(11)|`PIN(12);
    localparam [14:1] NOR2_OUT  = `PIN(1)|`PIN(4)|`PIN(10)|`PIN(13);

    // Hex inverter (7404, 7414):
    //   1A=1 1Y=2 | 2A=3 2Y=4 | 3A=5 3Y=6 | 4Y=8 4A=9 | 5Y=10 5A=11 | 6Y=12 6A=13
    localparam [14:1] HEX_IN    = `PIN(1)|`PIN(3)|`PIN(5)|`PIN(9)|`PIN(11)|`PIN(13);
    localparam [14:1] HEX_OUT   = `PIN(2)|`PIN(4)|`PIN(6)|`PIN(8)|`PIN(10)|`PIN(12);

    // Triple 3-input gate (7410, 7411, 7427):
    //   1A=1 1B=2 1C=13 1Y=12 | 2A=3 2B=4 2C=5 2Y=6 | 3A=9 3B=10 3C=11 3Y=8
    localparam [14:1] TRI3_IN   = `PIN(1)|`PIN(2)|`PIN(3)|`PIN(4)|`PIN(5)|`PIN(9)|`PIN(10)|`PIN(11)|`PIN(13);
    localparam [14:1] TRI3_OUT  = `PIN(6)|`PIN(8)|`PIN(12);

    // Dual 4-input gate (7420, 7421) - pins 3 and 11 are not connected:
    //   1A=1 1B=2 1C=4 1D=5 1Y=6 | 2Y=8 2A=9 2B=10 2C=12 2D=13
    localparam [14:1] DUAL4_IN  = `PIN(1)|`PIN(2)|`PIN(4)|`PIN(5)|`PIN(9)|`PIN(10)|`PIN(12)|`PIN(13);
    localparam [14:1] DUAL4_OUT = `PIN(6)|`PIN(8);

    // Quad tri-state buffer (74125: OE active-low, 74126: OE active-high):
    //   1OE=1 1A=2 1Y=3 | 2OE=4 2A=5 2Y=6 | 3Y=8 3A=9 3OE=10 | 4Y=11 4A=12 4OE=13
    localparam [14:1] BUF_IN    = `PIN(1)|`PIN(2)|`PIN(4)|`PIN(5)|`PIN(9)|`PIN(10)|`PIN(12)|`PIN(13);

    always @* begin
        // defaults: empty slot, nothing driven, nothing checked
        drive_mask = 14'd0;
        check_mask = 14'd0;
        expected   = 14'd0;
        part_bcd   = 20'h00000;
        valid      = 1'b0;

        case (ic_sel)
            // ---------------------------------------------------------------
            4'd0: begin // 7400 - quad 2-input NAND
                valid = 1'b1; part_bcd = 20'h07400;
                drive_mask = QUAD2_IN;  check_mask = QUAD2_OUT;
                expected[3]  = ~(p[1]  & p[2]);
                expected[6]  = ~(p[4]  & p[5]);
                expected[8]  = ~(p[9]  & p[10]);
                expected[11] = ~(p[12] & p[13]);
            end
            4'd1: begin // 7402 - quad 2-input NOR
                valid = 1'b1; part_bcd = 20'h07402;
                drive_mask = NOR2_IN;   check_mask = NOR2_OUT;
                expected[1]  = ~(p[2]  | p[3]);
                expected[4]  = ~(p[5]  | p[6]);
                expected[10] = ~(p[8]  | p[9]);
                expected[13] = ~(p[11] | p[12]);
            end
            4'd2: begin // 7404 - hex inverter
                valid = 1'b1; part_bcd = 20'h07404;
                drive_mask = HEX_IN;    check_mask = HEX_OUT;
                expected[2]  = ~p[1];
                expected[4]  = ~p[3];
                expected[6]  = ~p[5];
                expected[8]  = ~p[9];
                expected[10] = ~p[11];
                expected[12] = ~p[13];
            end
            4'd3: begin // 7408 - quad 2-input AND
                valid = 1'b1; part_bcd = 20'h07408;
                drive_mask = QUAD2_IN;  check_mask = QUAD2_OUT;
                expected[3]  = p[1]  & p[2];
                expected[6]  = p[4]  & p[5];
                expected[8]  = p[9]  & p[10];
                expected[11] = p[12] & p[13];
            end
            4'd4: begin // 7410 - triple 3-input NAND
                valid = 1'b1; part_bcd = 20'h07410;
                drive_mask = TRI3_IN;   check_mask = TRI3_OUT;
                expected[12] = ~(p[1] & p[2]  & p[13]);
                expected[6]  = ~(p[3] & p[4]  & p[5]);
                expected[8]  = ~(p[9] & p[10] & p[11]);
            end
            4'd5: begin // 7411 - triple 3-input AND
                valid = 1'b1; part_bcd = 20'h07411;
                drive_mask = TRI3_IN;   check_mask = TRI3_OUT;
                expected[12] = p[1] & p[2]  & p[13];
                expected[6]  = p[3] & p[4]  & p[5];
                expected[8]  = p[9] & p[10] & p[11];
            end
            4'd6: begin // 7414 - hex Schmitt-trigger inverter (same logic as 7404)
                valid = 1'b1; part_bcd = 20'h07414;
                drive_mask = HEX_IN;    check_mask = HEX_OUT;
                expected[2]  = ~p[1];
                expected[4]  = ~p[3];
                expected[6]  = ~p[5];
                expected[8]  = ~p[9];
                expected[10] = ~p[11];
                expected[12] = ~p[13];
            end
            4'd7: begin // 7420 - dual 4-input NAND
                valid = 1'b1; part_bcd = 20'h07420;
                drive_mask = DUAL4_IN;  check_mask = DUAL4_OUT;
                expected[6]  = ~(p[1] & p[2]  & p[4]  & p[5]);
                expected[8]  = ~(p[9] & p[10] & p[12] & p[13]);
            end
            4'd8: begin // 7421 - dual 4-input AND
                valid = 1'b1; part_bcd = 20'h07421;
                drive_mask = DUAL4_IN;  check_mask = DUAL4_OUT;
                expected[6]  = p[1] & p[2]  & p[4]  & p[5];
                expected[8]  = p[9] & p[10] & p[12] & p[13];
            end
            4'd9: begin // 7427 - triple 3-input NOR
                valid = 1'b1; part_bcd = 20'h07427;
                drive_mask = TRI3_IN;   check_mask = TRI3_OUT;
                expected[12] = ~(p[1] | p[2]  | p[13]);
                expected[6]  = ~(p[3] | p[4]  | p[5]);
                expected[8]  = ~(p[9] | p[10] | p[11]);
            end
            4'd10: begin // 7432 - quad 2-input OR
                valid = 1'b1; part_bcd = 20'h07432;
                drive_mask = QUAD2_IN;  check_mask = QUAD2_OUT;
                expected[3]  = p[1]  | p[2];
                expected[6]  = p[4]  | p[5];
                expected[8]  = p[9]  | p[10];
                expected[11] = p[12] | p[13];
            end
            4'd11: begin // 7486 - quad 2-input XOR
                valid = 1'b1; part_bcd = 20'h07486;
                drive_mask = QUAD2_IN;  check_mask = QUAD2_OUT;
                expected[3]  = p[1]  ^ p[2];
                expected[6]  = p[4]  ^ p[5];
                expected[8]  = p[9]  ^ p[10];
                expected[11] = p[12] ^ p[13];
            end
            4'd12: begin // 74125 - quad buffer, tri-state, OE active LOW
                valid = 1'b1; part_bcd = 20'h74125;
                drive_mask = BUF_IN;
                // only check an output while its buffer is enabled
                check_mask[3]  = ~p[1];   expected[3]  = p[2];
                check_mask[6]  = ~p[4];   expected[6]  = p[5];
                check_mask[8]  = ~p[10];  expected[8]  = p[9];
                check_mask[11] = ~p[13];  expected[11] = p[12];
            end
            4'd13: begin // 74126 - quad buffer, tri-state, OE active HIGH
                valid = 1'b1; part_bcd = 20'h74126;
                drive_mask = BUF_IN;
                check_mask[3]  = p[1];    expected[3]  = p[2];
                check_mask[6]  = p[4];    expected[6]  = p[5];
                check_mask[8]  = p[10];   expected[8]  = p[9];
                check_mask[11] = p[13];   expected[11] = p[12];
            end
            default: ; // empty slot
        endcase
    end

    `undef PIN

endmodule
