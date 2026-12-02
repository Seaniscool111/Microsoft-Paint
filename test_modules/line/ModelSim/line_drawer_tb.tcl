quit -sim
vlib work

vlog ../../../fsms/line_drawer.v
vlog line_drawer_tb.v

vsim work.line_drawer_tb
do wave.do
run -all
