onerror {resume}
quietly WaveActivateNextPane {} 0
add wave -noupdate /line_drawer_tb/clk
add wave -noupdate /line_drawer_tb/resetn
add wave -noupdate /line_drawer_tb/enable
add wave -noupdate /line_drawer_tb/click
add wave -noupdate -radix unsigned /line_drawer_tb/cursor_x
add wave -noupdate -radix unsigned /line_drawer_tb/cursor_y
add wave -noupdate /line_drawer_tb/waiting_for_p2
add wave -noupdate /line_drawer_tb/vga_write
add wave -noupdate -radix unsigned /line_drawer_tb/vga_x
add wave -noupdate -radix unsigned /line_drawer_tb/vga_y
add wave -noupdate /line_drawer_tb/UUT/y_Q
add wave -noupdate /line_drawer_tb/UUT/Y_D
WaveRestoreCursors {{Cursor 1} {0 ps} 0}
quietly wave cursor active 0
configure wave -namecolwidth 180
configure wave -valuecolwidth 80
configure wave -justifyvalue left
configure wave -signalnamewidth 0
configure wave -snapdistance 10
configure wave -datasetprefix 0
configure wave -rowmargin 4
configure wave -childrowmargin 2
configure wave -gridoffset 0
configure wave -gridperiod 1
configure wave -griddelta 40
configure wave -timeline 0
configure wave -timelineunits ns
update
WaveRestoreZoom {0 ps} {2000 ns}
