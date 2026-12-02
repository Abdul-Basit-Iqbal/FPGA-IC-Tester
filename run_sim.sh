#!/usr/bin/env sh
# Run the full-system simulation with Icarus Verilog.
#   ./sim/run_sim.sh          normal run
#   ./sim/run_sim.sh +vcd     also write sim/ic_tester.vcd for GTKWave
set -e
cd "$(dirname "$0")/.."
iverilog -g2005 -Wall -o sim/tb.vvp -s tb_ic_tester -c sim/files.f
vvp -n sim/tb.vvp "$@" | tee sim/sim.log
grep -q "ALL .* CHECKS PASSED" sim/sim.log
