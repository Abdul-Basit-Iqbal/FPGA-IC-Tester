@echo off
rem Run the full-system simulation with Icarus Verilog on Windows.
rem   sim\run_sim.bat          normal run
rem   sim\run_sim.bat +vcd     also write sim\ic_tester.vcd for GTKWave
cd /d "%~dp0.."
iverilog -g2005 -Wall -o sim\tb.vvp -s tb_ic_tester -c sim\files.f
if errorlevel 1 goto :fail
vvp -n sim\tb.vvp %*
goto :eof
:fail
echo Compilation failed.
exit /b 1
