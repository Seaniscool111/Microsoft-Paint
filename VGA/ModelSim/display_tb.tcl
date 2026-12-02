# stop any simulation that is currently running
quit -sim

# create the default "work" library
vlib work

# Compile display and all integrated modules
vlog ../display.v
vlog ../vga_adapter/*.v
vlog ../../fsms/colour_FSM.v
vlog ../../fsms/tool_FSM.v
vlog ../../fsms/line_drawer.v
vlog ../../fsms/erase_FSM.v
vlog ../../cursor/*.v
vlog ../../Tools/Brush/brush_renderer_new.v
vlog ../../test_modules/test_main/pen_size.v
vlog ../../ps2_controller/*.v

# Compile the testbench in the current ModelSim folder
vlog display_tb.v

# Start simulation
vsim work.display_tb -Lf 220model -Lf altera_mf_ver -Lf verilog

# Add all signals to the waveform automatically
add wave -r /*

# Run simulation
run -all
