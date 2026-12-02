# FPGA IC Tester

An open-source **digital IC tester written in Verilog** for FPGA boards.
Plug a 74-series logic chip into a socket wired to the FPGA, press a button,
and the tester runs every possible input combination through the chip and
tells you **PASS**, **FAIL (and on which pin)**, or **which chip it is**.

The first supported board is the **TUL PYNQ-Z2** (Xilinx Zynq XC7Z020), but the
test engine is board-independent and easy to port.

[![Simulation](https://github.com/Abdul-Basit-Iqbal/fpga-ic-tester/actions/workflows/simulate.yml/badge.svg)](https://github.com/Abdul-Basit-Iqbal/fpga-ic-tester/actions/workflows/simulate.yml)

> **Status - v0.1:** the design passes a full-system simulation (100 checks)
> and synthesises cleanly. It has **not yet been tested on real hardware.**
> Hardware test reports are very welcome.

---

## Features

- **Exhaustive functional test** - all 4,096 input combinations on the 12
  signal pins of a 14-pin DIP, about 8 ms per chip
- **Manual mode** - choose a part with the buttons and test it
- **Auto-identify mode** - tries every part in the library and names the chip
- **Fault location** - reports the first output pin that gave a wrong value
- **Text report over UART** (115200 baud) plus LED indication
- **Safe by design** - the socket is only driven during a test and released
  afterwards; testing stops at the first mismatch to keep any pin contention short
- **Easy to extend** - each chip is a few lines in one file (`rtl/ic_library.v`)

## Supported ICs (v0.1)

Combinational 14-pin parts, tested at **3.3 V** (use the 74HC / 74AC / 74LVC
families - see *Safety* below).

| Slot (LD3..LD0) | Part   | Function                        |
|:---:|:-------|:----------------------------------------|
| 0  `0000` | 7400  | Quad 2-input NAND |
| 1  `0001` | 7402  | Quad 2-input NOR |
| 2  `0010` | 7404  | Hex inverter |
| 3  `0011` | 7408  | Quad 2-input AND |
| 4  `0100` | 7410  | Triple 3-input NAND |
| 5  `0101` | 7411  | Triple 3-input AND |
| 6  `0110` | 7414  | Hex Schmitt-trigger inverter |
| 7  `0111` | 7420  | Dual 4-input NAND |
| 8  `1000` | 7421  | Dual 4-input AND |
| 9  `1001` | 7427  | Triple 3-input NOR |
| 10 `1010` | 7432  | Quad 2-input OR |
| 11 `1011` | 7486  | Quad 2-input XOR |
| 12 `1100` | 74125 | Quad tri-state buffer (OE active low) |
| 13 `1101` | 74126 | Quad tri-state buffer (OE active high) |

## How it works

```
            +----------------------- FPGA (PYNQ-Z2) -----------------------+
 buttons -->| debounce --> control --> ic_tester_core ----------> socket  |--470R--> IC pins 1-6, 8-13
            |                 |          |   ^   (drive inputs,    pins   |
            |                 |          v   |    read outputs)           |
            |                 |       ic_library  (golden truth tables)   |
 LEDs   <---|-----------------+                                          |
 UART   <---|--- result_reporter <-- uart_tx                             |
            +------------------------------------------------------------+
```

1. `ic_library.v` describes each chip: which pins are inputs, which are
   outputs, and the expected output for any input pattern.
2. `ic_tester_core.v` steps a counter through all 4,096 patterns, drives the
   chip's input pins, waits 2 us, and compares the outputs with the library.
3. The first mismatch stops the test and its pin number is reported.

## Repository layout

```
rtl/                  synthesisable Verilog
  ic_library.v        chip definitions (edit this to add ICs)
  ic_tester_core.v    board-independent test engine
  pynq_z2_top.v       PYNQ-Z2 top level (buttons, LEDs, socket, UART)
  result_reporter.v   formats the text lines
  uart_tx.v, debounce.v
constraints/
  pynq_z2.xdc         PYNQ-Z2 pin assignments
sim/
  tb_ic_tester.v      full-system testbench
  ic_models.v         simulated "real" chips (good, faulty, wrong, missing)
  run_sim.sh / .bat   one-click simulation
scripts/
  build_pynq_z2.tcl   Vivado batch build
docs/
  wiring.md           socket wiring and safety notes
```

## Quick start

### 1. Simulate (no board needed)

Install [Icarus Verilog](https://bleyer.org/icarus/) (Windows) or
`sudo apt install iverilog` (Linux), then from the repository folder:

```bat
sim\run_sim.bat            :: Windows
```
```sh
./sim/run_sim.sh           # Linux / macOS
```

You should see the UART text the board would print, ending with
`ALL 100 CHECKS PASSED`. Add `+vcd` to save waveforms for
[GTKWave](https://gtkwave.sourceforge.net/).

### 2. Build the bitstream

With Vivado installed:

```sh
vivado -mode batch -source scripts/build_pynq_z2.tcl
```

The bitstream is written to `build/ic_tester_pynq_z2.bit`.
(An open-source alternative for the XC7Z020 is the
[openXC7](https://github.com/openXC7) toolchain - contributions of a build
script for it are welcome.)

### 3. Program the PYNQ-Z2

Set the boot jumper to **JTAG**, connect the micro-USB cable, power on, open
Vivado **Hardware Manager -> Open Target -> Auto Connect -> Program Device** and
select the `.bit` file. LD5 blinks blue when the design is running.

### 4. Wire the socket

See **[docs/wiring.md](docs/wiring.md)**. In short: IC pin *n* connects to
Arduino-header pin **AR(n-1)** through a **470 ohm resistor**; pin 7 to GND,
pin 14 to **3.3 V**.

## Using the tester

| Control | Action |
|---|---|
| BTN0 | Test the selected IC |
| BTN1 / BTN2 | Select next / previous IC |
| BTN3 | Auto-identify the IC in the socket |

| Indicator | Meaning |
|---|---|
| LD0-LD3 | Selected slot number in binary (table above) |
| LD4 blue, blinking | Test running |
| LD4 green / red | Last result PASS / FAIL |
| LD5 blue heartbeat | Design is running |

Connect a **3.3 V** USB-serial adapter (RX to PMOD JA pin 1, GND to a PMOD GND
pin) and open a terminal at **115200 8-N-1** to see messages like:

```
FPGA IC Tester v0.1
Selected : 7408
IC 7408  : PASS
IC 7408  : FAIL, pin 06
IC 7486  : PASS (auto)
AUTO     : no match
```

## Safety - please read

- **3.3 V only.** The PYNQ-Z2 header pins are 3.3 V and are **not 5 V tolerant**.
  Power the chip under test from the board's **3.3 V** pin, never 5 V.
- **Use CMOS parts rated for 3.3 V** (74HC, 74AC, 74LVC). Classic **74LS / 74
  TTL** chips need 5 V and must **not** be connected directly - they need a
  level-shifting adapter (planned).
- **Fit the 470 ohm series resistors.** They limit current if a pin is driven
  by both the FPGA and the chip (e.g. wrong chip inserted, auto-identify).
- **Insert and remove chips with the board powered off.**
- Use at your own risk; see the licence.

## Adding a new IC

1. In `rtl/ic_library.v`, add a `case` entry with the next free slot number,
   set `drive_mask`, `check_mask` and `part_bcd`, write the output equations
   using datasheet pin numbers, and increase `IC_COUNT`.
2. Add a matching behavioural model to `sim/ic_models.v` and a test to
   `sim/tb_ic_tester.v`.
3. Run the simulation, then open a pull request.

## Known limitations

- **Look-alike chips.** The tester checks logic, not part markings. A 7414
  behaves exactly like a 7404, and - because a disabled tri-state output reads
  as 0 through the pull-downs - a **74126 behaves like a 7408**. Auto-identify
  reports the first match in slot order.
- **No high-impedance detection** yet, so tri-state outputs are only checked
  while enabled.
- **Combinational 14-pin ICs only** in v0.1; no flip-flops, counters or
  open-collector parts yet.
- **Logic test only** - no measurement of voltage levels, current draw or speed.

## Roadmap

- [ ] Hardware test on PYNQ-Z2 and published bitstream release
- [ ] Bias-resistor network for high-Z (tri-state) detection
- [ ] Sequential ICs (7474, 7476, 7490, 74161, 74164, 74595 ...) using test vector files
- [ ] 16-pin ICs (74138, 74139, 74151, 74153, 74157, CD4511 ...)
- [ ] Open-collector parts (7401, 7403, 7405, 7406, 7407) with pull-ups
- [ ] 5 V TTL adapter board with level shifters
- [ ] PYNQ Python / Jupyter front-end through the Zynq ARM cores
- [ ] Ports to other FPGA boards (Basys 3, Arty A7, DE10-Lite ...)

## Contributing

Bug reports, hardware test results, new chip definitions and board ports are
all welcome - please open an issue or a pull request. Run the simulation
before submitting; GitHub Actions runs it automatically on every push.

## Licence

Released under the [MIT Licence](LICENSE). Chip pin-outs were written from
public datasheets; no vendor IP or generated files are included.
