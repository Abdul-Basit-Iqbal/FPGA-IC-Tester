## ============================================================================
##  pynq_z2.xdc  -  Pin constraints for TUL PYNQ-Z2 (XC7Z020-1CLG400C)
## ----------------------------------------------------------------------------
##  Part of FPGA IC Tester
##  SPDX-License-Identifier: MIT
##
##  Package pins taken from the PYNQ-Z2 base-overlay constraints / board
##  reference manual. All I/O on these headers is 3.3 V (LVCMOS33).
##  NEVER connect 5 V signals to any of these pins.
## ============================================================================

## ---- 125 MHz clock ---------------------------------------------------------
set_property -dict { PACKAGE_PIN H16  IOSTANDARD LVCMOS33 } [get_ports { sysclk }]
create_clock -name sys_clk -period 8.000 -waveform {0.000 4.000} [get_ports { sysclk }]

## ---- Push buttons (active high) -------------------------------------------
set_property -dict { PACKAGE_PIN D19  IOSTANDARD LVCMOS33 } [get_ports { btn[0] }]
set_property -dict { PACKAGE_PIN D20  IOSTANDARD LVCMOS33 } [get_ports { btn[1] }]
set_property -dict { PACKAGE_PIN L20  IOSTANDARD LVCMOS33 } [get_ports { btn[2] }]
set_property -dict { PACKAGE_PIN L19  IOSTANDARD LVCMOS33 } [get_ports { btn[3] }]

## ---- LEDs LD0-LD3 ---------------------------------------------------------
set_property -dict { PACKAGE_PIN R14  IOSTANDARD LVCMOS33 } [get_ports { led[0] }]
set_property -dict { PACKAGE_PIN P14  IOSTANDARD LVCMOS33 } [get_ports { led[1] }]
set_property -dict { PACKAGE_PIN N16  IOSTANDARD LVCMOS33 } [get_ports { led[2] }]
set_property -dict { PACKAGE_PIN M14  IOSTANDARD LVCMOS33 } [get_ports { led[3] }]

## ---- RGB LEDs LD4 / LD5 ---------------------------------------------------
set_property -dict { PACKAGE_PIN L15  IOSTANDARD LVCMOS33 } [get_ports { led4_b }]
set_property -dict { PACKAGE_PIN G17  IOSTANDARD LVCMOS33 } [get_ports { led4_g }]
set_property -dict { PACKAGE_PIN N15  IOSTANDARD LVCMOS33 } [get_ports { led4_r }]
set_property -dict { PACKAGE_PIN G14  IOSTANDARD LVCMOS33 } [get_ports { led5_b }]
set_property -dict { PACKAGE_PIN L14  IOSTANDARD LVCMOS33 } [get_ports { led5_g }]
set_property -dict { PACKAGE_PIN M15  IOSTANDARD LVCMOS33 } [get_ports { led5_r }]

## ---- IC socket on the Arduino header --------------------------------------
##  ar[k] = Arduino pin AR k = IC pin (k+1).  AR6 and AR13 are left unused
##  (IC pins 7 and 14 are GND and 3.3 V, wired to the power pins instead).
##  Weak pull-downs give an empty socket / floating pin a defined 0.
set_property -dict { PACKAGE_PIN T14  IOSTANDARD LVCMOS33 PULLTYPE PULLDOWN } [get_ports { ar[0]  }] ;# IC pin 1
set_property -dict { PACKAGE_PIN U12  IOSTANDARD LVCMOS33 PULLTYPE PULLDOWN } [get_ports { ar[1]  }] ;# IC pin 2
set_property -dict { PACKAGE_PIN U13  IOSTANDARD LVCMOS33 PULLTYPE PULLDOWN } [get_ports { ar[2]  }] ;# IC pin 3
set_property -dict { PACKAGE_PIN V13  IOSTANDARD LVCMOS33 PULLTYPE PULLDOWN } [get_ports { ar[3]  }] ;# IC pin 4
set_property -dict { PACKAGE_PIN V15  IOSTANDARD LVCMOS33 PULLTYPE PULLDOWN } [get_ports { ar[4]  }] ;# IC pin 5
set_property -dict { PACKAGE_PIN T15  IOSTANDARD LVCMOS33 PULLTYPE PULLDOWN } [get_ports { ar[5]  }] ;# IC pin 6
set_property -dict { PACKAGE_PIN R16  IOSTANDARD LVCMOS33 PULLTYPE PULLDOWN } [get_ports { ar[6]  }] ;# (unused - pin 7 is GND)
set_property -dict { PACKAGE_PIN U17  IOSTANDARD LVCMOS33 PULLTYPE PULLDOWN } [get_ports { ar[7]  }] ;# IC pin 8
set_property -dict { PACKAGE_PIN V17  IOSTANDARD LVCMOS33 PULLTYPE PULLDOWN } [get_ports { ar[8]  }] ;# IC pin 9
set_property -dict { PACKAGE_PIN V18  IOSTANDARD LVCMOS33 PULLTYPE PULLDOWN } [get_ports { ar[9]  }] ;# IC pin 10
set_property -dict { PACKAGE_PIN T16  IOSTANDARD LVCMOS33 PULLTYPE PULLDOWN } [get_ports { ar[10] }] ;# IC pin 11
set_property -dict { PACKAGE_PIN R17  IOSTANDARD LVCMOS33 PULLTYPE PULLDOWN } [get_ports { ar[11] }] ;# IC pin 12
set_property -dict { PACKAGE_PIN P18  IOSTANDARD LVCMOS33 PULLTYPE PULLDOWN } [get_ports { ar[12] }] ;# IC pin 13
set_property -dict { PACKAGE_PIN N17  IOSTANDARD LVCMOS33 PULLTYPE PULLDOWN } [get_ports { ar[13] }] ;# (unused - pin 14 is VCC)

## ---- UART text output: PMOD JA pin 1 -> RX of a 3.3 V USB-serial adapter --
set_property -dict { PACKAGE_PIN Y18  IOSTANDARD LVCMOS33 } [get_ports { uart_txd }]

## ---- Asynchronous I/O: no timing relationship to sysclk -------------------
set_false_path -from [get_ports { btn[*] ar[*] }]
set_false_path -to   [get_ports { led[*] led4_* led5_* ar[*] uart_txd }]
