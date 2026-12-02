# Wiring the IC socket to the PYNQ-Z2

The socket is wired to the **Arduino shield header** of the PYNQ-Z2 (digital
pins 0-13, called **AR0-AR13** in the PYNQ-Z2 manual) because its pins are
clearly numbered on the board. The rule is simple:

> **IC pin *n*  ->  470 ohm resistor  ->  Arduino pin AR(*n* - 1)**
> for *n* = 1..6 and 8..13.
> IC pin 7 -> **GND**, IC pin 14 -> **3.3 V**.

| IC pin | Connect to | Notes |
|:---:|:---|:---|
| 1  | AR0  via 470 ohm | |
| 2  | AR1  via 470 ohm | |
| 3  | AR2  via 470 ohm | |
| 4  | AR3  via 470 ohm | |
| 5  | AR4  via 470 ohm | |
| 6  | AR5  via 470 ohm | |
| 7  | **GND** | AR6 is not used |
| 8  | AR7  via 470 ohm | |
| 9  | AR8  via 470 ohm | |
| 10 | AR9  via 470 ohm | |
| 11 | AR10 via 470 ohm | |
| 12 | AR11 via 470 ohm | |
| 13 | AR12 via 470 ohm | |
| 14 | **3.3 V** | AR13 is not used. **Never 5 V.** |

Also fit a **100 nF ceramic capacitor** between IC pin 14 and pin 7, close to
the socket.

UART (optional): PMOD **JA pin 1** -> RX of a **3.3 V** USB-serial adapter,
and PMOD GND -> adapter GND. Do not connect the adapter's TX or 5 V pins.

```
                14-pin DIP socket (top view)
                   +-----U-----+
  AR0  --470R-- 1  |o          | 14 -- 3.3V
  AR1  --470R-- 2  |           | 13 --470R-- AR12
  AR2  --470R-- 3  |           | 12 --470R-- AR11
  AR3  --470R-- 4  |           | 11 --470R-- AR10
  AR4  --470R-- 5  |           | 10 --470R-- AR9
  AR5  --470R-- 6  |           |  9 --470R-- AR8
         GND -- 7  |           |  8 --470R-- AR7
                   +-----------+
```

## Why the 470 ohm resistors?

When the tester drives a pin that is actually an *output* of the chip (wrong
chip, auto-identify, damaged chip), the FPGA and the IC would fight each
other. The resistor limits that current to about 7 mA, which is safe for both.
It has no effect on normal testing of CMOS inputs.

## Parts list

- 14-pin DIP socket - a ZIF (zero-insertion-force) socket is best
- 12 x 470 ohm resistors (anything from 330 ohm to 1 kohm works)
- 1 x 100 nF ceramic capacitor
- Breadboard or prototype shield and jumper wires
- Optional: 3.3 V USB-serial adapter (CP2102, CH340, FT232 set to 3.3 V)

## Voltage levels

The PYNQ-Z2 I/O is **3.3 V and not 5 V tolerant**. Test 74HC, 74AC or 74LVC
chips powered from 3.3 V. Classic 74LS/74 TTL parts need 5 V and must not be
wired directly to the board.
