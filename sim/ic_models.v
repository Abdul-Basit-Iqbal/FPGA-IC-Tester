// ============================================================================
//  ic_models.v  -  Behavioural models of real chips, for simulation only
// ----------------------------------------------------------------------------
//  Part of FPGA IC Tester
//  SPDX-License-Identifier: MIT
//
//  `chip` selects which part is "plugged into the socket":
//      0 7400   1 7402   2 7404   3 7408   4 7410   5 7411   6 7414
//      7 7420   8 7421   9 7427  10 7432  11 7486  12 74125 13 74126
//     31 = empty socket
//  `stuck_low` forces the chosen output pins to 0, to model a damaged chip.
//
//  Written independently of rtl/ic_library.v (gate-by-gate, from datasheet
//  pin-outs) so the simulation really checks the library.
// ============================================================================
`timescale 1ns / 1ps

module ic_models (
    input  wire [4:0]  chip,
    input  wire [14:1] stuck_low,
    inout  wire [14:1] pins
);
    reg [14:1] y;      // output values
    reg [14:1] oe;     // which pins this chip drives

    // one 2-input gate:  type 0=NAND 1=NOR 2=AND 3=OR 4=XOR
    task g2(input integer t, input integer a, input integer b, input integer o);
        begin
            oe[o] = 1'b1;
            case (t)
                0: y[o] = !(pins[a] && pins[b]);
                1: y[o] = !(pins[a] || pins[b]);
                2: y[o] =  (pins[a] && pins[b]);
                3: y[o] =  (pins[a] || pins[b]);
                4: y[o] =  (pins[a] != pins[b]);
            endcase
        end
    endtask

    // one 3-input gate:  0=NAND 1=NOR 2=AND
    task g3(input integer t, input integer a, input integer b, input integer c, input integer o);
        begin
            oe[o] = 1'b1;
            case (t)
                0: y[o] = !(pins[a] && pins[b] && pins[c]);
                1: y[o] = !(pins[a] || pins[b] || pins[c]);
                2: y[o] =  (pins[a] && pins[b] && pins[c]);
            endcase
        end
    endtask

    // one 4-input gate:  0=NAND 2=AND
    task g4(input integer t, input integer a, input integer b, input integer c, input integer d, input integer o);
        begin
            oe[o] = 1'b1;
            y[o]  = pins[a] && pins[b] && pins[c] && pins[d];
            if (t == 0) y[o] = !y[o];
        end
    endtask

    // inverter
    task inv(input integer a, input integer o);
        begin
            oe[o] = 1'b1;
            y[o]  = !pins[a];
        end
    endtask

    // tri-state buffer; active_low selects 74125 (1) or 74126 (0) behaviour
    task tbuf(input integer en, input integer a, input integer o, input integer active_low);
        begin
            oe[o] = active_low ? (pins[en] == 1'b0) : (pins[en] == 1'b1);
            y[o]  = pins[a];
        end
    endtask

    // explicit sensitivity list: the tasks read `pins` directly
    always @(pins or chip or stuck_low) begin
        y  = 14'd0;
        oe = 14'd0;
        case (chip)
            0, 3, 10, 11: begin   // quad 2-input: 7400 7408 7432 7486
                g2((chip == 0) ? 0 : (chip == 3) ? 2 : (chip == 10) ? 3 : 4, 1, 2, 3);
                g2((chip == 0) ? 0 : (chip == 3) ? 2 : (chip == 10) ? 3 : 4, 4, 5, 6);
                g2((chip == 0) ? 0 : (chip == 3) ? 2 : (chip == 10) ? 3 : 4, 9, 10, 8);
                g2((chip == 0) ? 0 : (chip == 3) ? 2 : (chip == 10) ? 3 : 4, 12, 13, 11);
            end
            1: begin              // 7402 quad NOR, outputs on pins 1 4 10 13
                g2(1, 2, 3, 1);
                g2(1, 5, 6, 4);
                g2(1, 8, 9, 10);
                g2(1, 11, 12, 13);
            end
            2, 6: begin           // 7404 / 7414 hex inverter
                inv(1, 2);  inv(3, 4);   inv(5, 6);
                inv(9, 8);  inv(11, 10); inv(13, 12);
            end
            4, 5, 9: begin        // 7410 / 7411 / 7427 triple 3-input
                g3((chip == 4) ? 0 : (chip == 5) ? 2 : 1, 1, 2, 13, 12);
                g3((chip == 4) ? 0 : (chip == 5) ? 2 : 1, 3, 4, 5, 6);
                g3((chip == 4) ? 0 : (chip == 5) ? 2 : 1, 9, 10, 11, 8);
            end
            7, 8: begin           // 7420 / 7421 dual 4-input
                g4((chip == 7) ? 0 : 2, 1, 2, 4, 5, 6);
                g4((chip == 7) ? 0 : 2, 9, 10, 12, 13, 8);
            end
            12, 13: begin         // 74125 / 74126 quad tri-state buffer
                tbuf(1, 2, 3, chip == 12);
                tbuf(4, 5, 6, chip == 12);
                tbuf(10, 9, 8, chip == 12);
                tbuf(13, 12, 11, chip == 12);
            end
            default: ;            // empty socket
        endcase
        y = y & ~stuck_low;
    end

    genvar i;
    generate
        for (i = 1; i <= 14; i = i + 1) begin : g_drv
            assign pins[i] = oe[i] ? y[i] : 1'bz;
        end
    endgenerate
endmodule
