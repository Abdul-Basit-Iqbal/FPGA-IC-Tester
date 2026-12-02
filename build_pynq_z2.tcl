# ============================================================================
#  build_pynq_z2.tcl  -  Build the PYNQ-Z2 bitstream with Vivado (batch mode)
# ----------------------------------------------------------------------------
#  Part of FPGA IC Tester
#  SPDX-License-Identifier: MIT
#
#  From the repository root run:
#      vivado -mode batch -source scripts/build_pynq_z2.tcl
#
#  Output:  build/ic_tester_pynq_z2.bit   (+ timing and utilisation reports)
#  Works with the free Vivado "Standard" edition, which supports the
#  XC7Z020. (Not yet built on real hardware - please report results.)
# ============================================================================

set part     xc7z020clg400-1
set top      pynq_z2_top
set root     [file normalize [file dirname [info script]]/..]
set out      $root/build

file mkdir $out

read_verilog [list \
    $root/rtl/ic_library.v \
    $root/rtl/ic_tester_core.v \
    $root/rtl/debounce.v \
    $root/rtl/uart_tx.v \
    $root/rtl/result_reporter.v \
    $root/rtl/pynq_z2_top.v ]
read_xdc $root/constraints/pynq_z2.xdc

synth_design   -top $top -part $part
opt_design
place_design
route_design

report_utilization    -file $out/utilization.rpt
report_timing_summary -file $out/timing.rpt
report_drc            -file $out/drc.rpt

write_bitstream -force $out/ic_tester_pynq_z2.bit
puts "\n*** Bitstream written to $out/ic_tester_pynq_z2.bit ***\n"
