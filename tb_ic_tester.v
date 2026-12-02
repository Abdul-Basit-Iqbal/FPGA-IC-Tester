// ============================================================================
//  tb_ic_tester.v  -  Full-system testbench (top level + simulated chips)
// ----------------------------------------------------------------------------
//  Part of FPGA IC Tester
//  SPDX-License-Identifier: MIT
//
//  Presses the board buttons, "plugs in" simulated chips (good, damaged,
//  wrong, missing), decodes the UART text and checks every line.
//
//  The socket is wired like the real hardware: each FPGA pin reaches the chip
//  through a series resistor (rtran) and has a weak pull-down, so pin
//  contention resolves the way it would on the bench instead of becoming X.
//
//  Run:  sim/run_sim.sh   (Linux / macOS)   or   sim\run_sim.bat   (Windows)
//  Add +vcd to the vvp command line to dump waves for GTKWave.
// ============================================================================
`timescale 1ns / 1ps

module tb_ic_tester;

    // Small values so the simulation runs in seconds
    localparam integer SETTLE   = 8;
    localparam integer DEBOUNCE = 4;
    localparam integer CPB      = 8;          // UART clocks per bit
    localparam integer CLK_NS   = 8;          // 125 MHz
    localparam integer BIT_NS   = CPB * CLK_NS;

    localparam [4:0] EMPTY = 5'd31;

    // ------------------------------------------------------------------
    //  DUT and the simulated socket
    // ------------------------------------------------------------------
    reg         clk = 1'b0;
    reg  [3:0]  btn = 4'd0;
    wire [3:0]  led;
    wire        led4_r, led4_g, led4_b, led5_r, led5_g, led5_b;
    wire [13:0] ar;
    wire        uart;

    reg  [4:0]  chip      = EMPTY;
    reg  [14:1] stuck_low = 14'd0;
    wire [14:1] socket;

    always #(CLK_NS / 2) clk = ~clk;

    pynq_z2_top #(
        .SETTLE_CYCLES   (SETTLE),
        .DEBOUNCE_CYCLES (DEBOUNCE),
        .CLKS_PER_BIT    (CPB)
    ) dut (
        .sysclk (clk),   .btn (btn),     .led (led),
        .led4_r (led4_r), .led4_g (led4_g), .led4_b (led4_b),
        .led5_r (led5_r), .led5_g (led5_g), .led5_b (led5_b),
        .ar     (ar),    .uart_txd (uart)
    );

    genvar i;
    generate
        for (i = 1; i <= 14; i = i + 1) begin : g_sock
            assign (weak0, highz1) ar[i-1] = 1'b0;          // FPGA PULLDOWN
            if (i != 7 && i != 14) begin : g_res
                rtran r_series (ar[i-1], socket[i]);        // 470 ohm resistor
            end
        end
    endgenerate

    ic_models u_chip (.chip(chip), .stuck_low(stuck_low), .pins(socket));

    // ------------------------------------------------------------------
    //  UART receiver: collects complete text lines
    // ------------------------------------------------------------------
    integer errors     = 0;
    integer checks     = 0;
    integer lines_seen = 0;
    integer sel        = 0;     // testbench copy of the selected slot

    reg [191:0] cur_line = 192'd0;
    reg [191:0] line_log [0:127];
    integer     lines_rx = 0;
    reg  [7:0]  ch;
    integer     k;
    reg         rx_enable = 1'b0;

    initial begin
        wait (rx_enable);
        forever begin
            @(negedge uart);
            #(BIT_NS + BIT_NS / 2);
            for (k = 0; k < 8; k = k + 1) begin
                ch[k] = uart;
                #(BIT_NS);
            end
            if (uart !== 1'b1) begin
                $display("ERROR: UART framing error at %0t", $time);
                errors = errors + 1;
            end
            if (ch == 8'h0A) begin
                line_log[lines_rx] = cur_line;
                $display("  UART> %s", cur_line);
                lines_rx = lines_rx + 1;
                cur_line = 192'd0;
            end else if (ch != 8'h0D) begin
                cur_line = {cur_line[183:0], ch};
            end
        end
    end

    // ------------------------------------------------------------------
    //  Helpers
    // ------------------------------------------------------------------

    function [39:0] part_name(input integer slot);
        case (slot)
            0: part_name = "7400 ";   1: part_name = "7402 ";   2: part_name = "7404 ";
            3: part_name = "7408 ";   4: part_name = "7410 ";   5: part_name = "7411 ";
            6: part_name = "7414 ";   7: part_name = "7420 ";   8: part_name = "7421 ";
            9: part_name = "7427 ";  10: part_name = "7432 ";  11: part_name = "7486 ";
           12: part_name = "74125";  13: part_name = "74126";
            default: part_name = "?????";
        endcase
    endfunction

    task press(input integer b);
        begin
            btn[b] = 1'b1;
            repeat (DEBOUNCE + 10) @(posedge clk);
            btn[b] = 1'b0;
            repeat (DEBOUNCE + 10) @(posedge clk);
        end
    endtask

    task expect_line(input [191:0] exp);
        begin
            lines_seen = lines_seen + 1;
            wait (lines_rx >= lines_seen);
            checks = checks + 1;
            if (line_log[lines_seen - 1] !== exp) begin
                errors = errors + 1;
                $display("ERROR: expected \"%s\"", exp);
                $display("            got \"%s\"", line_log[lines_seen - 1]);
            end
        end
    endtask

    task expect_released;
        begin
            checks = checks + 1;
            if (dut.u_core.pin_oe !== 14'd0) begin
                errors = errors + 1;
                $display("ERROR: socket still driven after test (pin_oe=%b)", dut.u_core.pin_oe);
            end
        end
    endtask

    task check_leds(input pass_expected);
        begin
            checks = checks + 1;
            if (dut.result_valid !== 1'b1 || dut.result_pass !== pass_expected) begin
                errors = errors + 1;
                $display("ERROR: result LED state wrong (valid=%b pass=%b)",
                         dut.result_valid, dut.result_pass);
            end
        end
    endtask

    task select_slot(input integer target);
        begin
            while (sel != target) begin
                press(1);
                sel = (sel + 1) % 14;
                expect_line({"Selected : ", part_name(sel), "        "});
            end
        end
    endtask

    task run_test_expect_pass(input integer slot);
        begin
            press(0);
            expect_line({"IC ", part_name(slot), " : ", "PASS         "});
            expect_released;
            check_leds(1'b1);
        end
    endtask

    task run_test_expect_fail(input integer slot, input [15:0] pin_txt);
        begin
            press(0);
            expect_line({"IC ", part_name(slot), " : ", "FAIL, pin ", pin_txt, " "});
            expect_released;
            check_leds(1'b0);
        end
    endtask

    // ------------------------------------------------------------------
    //  Test sequence
    // ------------------------------------------------------------------
    integer s;
    initial begin
        if ($test$plusargs("vcd")) begin
            $dumpfile("sim/ic_tester.vcd");
            $dumpvars(0, tb_ic_tester);
        end

        wait (dut.rst == 1'b0);
        rx_enable = 1'b1;

        $display("\n== Power-up banner");
        expect_line("FPGA IC Tester v0.1     ");

        $display("\n== 1. Every good chip passes its own test");
        for (s = 0; s < 14; s = s + 1) begin
            chip = s;
            select_slot(s);
            run_test_expect_pass(s);
        end

        $display("\n== 2. Selection wraps around (next from 74126 -> 7400, prev -> 74126)");
        press(1); sel = 0;
        expect_line({"Selected : ", part_name(0), "        "});
        press(2); sel = 13;
        expect_line({"Selected : ", part_name(13), "        "});

        $display("\n== 3. Damaged 7408 (output pin 6 stuck low) fails at pin 06");
        chip = 3; stuck_low = 14'd0; stuck_low[6] = 1'b1;
        select_slot(3);
        run_test_expect_fail(3, "06");
        stuck_low = 14'd0;

        $display("\n== 4. Damaged 7402 (output pin 13 stuck low) fails at pin 13");
        chip = 1; stuck_low[13] = 1'b1;
        press(2); sel = 2; expect_line({"Selected : ", part_name(2), "        "});
        press(2); sel = 1; expect_line({"Selected : ", part_name(1), "        "});
        run_test_expect_fail(1, "13");
        stuck_low = 14'd0;

        $display("\n== 5. Wrong chip: 7432 in the socket, 7408 selected -> FAIL pin 03");
        chip = 10;
        select_slot(3);
        run_test_expect_fail(3, "03");

        $display("\n== 6. Empty socket, 7400 selected -> FAIL pin 03");
        chip = EMPTY;
        select_slot(0);
        run_test_expect_fail(0, "03");

        $display("\n== 7. Auto-identify");
        chip = 11;                                   // 7486
        press(3);
        expect_line({"IC ", part_name(11), " : ", "PASS (auto)  "});
        expect_released; check_leds(1'b1);
        checks = checks + 1;
        if (led !== 4'd11) begin errors = errors + 1; $display("ERROR: LEDs should show slot 11"); end
        sel = 11;                                    // tester adopted the found IC

        chip = 12;                                   // 74125 (tri-state)
        press(3);
        expect_line({"IC ", part_name(12), " : ", "PASS (auto)  "});
        sel = 12;

        // Known look-alike: with pull-downs a disabled 74126 output reads 0,
        // so "Y = A when OE" is exactly a 7408 AND gate on the same pins.
        // Auto-identify therefore reports the first match, 7408.
        // (See README "Known limitations".)
        chip = 13;                                   // 74126
        press(3);
        expect_line({"IC ", part_name(3), " : ", "PASS (auto)  "});
        sel = 3;

        chip = 6;                                    // 7414 is logically a 7404 (look-alike)
        press(3);
        expect_line({"IC ", part_name(2), " : ", "PASS (auto)  "});
        sel = 2;

        chip = 12; stuck_low[8] = 1'b1;              // damaged 74125 -> nothing matches
        press(3);
        expect_line({"AUTO     : ", "no match     "});
        expect_released; check_leds(1'b0);
        stuck_low = 14'd0;

        chip = EMPTY;                                // empty socket
        press(3);
        expect_line({"AUTO     : ", "no match     "});

        // ------------------------------------------------------------------
        $display("\n==================================================");
        if (errors == 0)
            $display("  ALL %0d CHECKS PASSED", checks);
        else
            $display("  %0d OF %0d CHECKS FAILED", errors, checks);
        $display("==================================================\n");
        $finish;
    end

    // watchdog
    initial begin
        #(200_000_000);
        $display("ERROR: simulation timeout");
        $finish;
    end

endmodule
