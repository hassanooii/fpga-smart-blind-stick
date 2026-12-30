# ModelSim script: from the ModelSim transcript run   do run_sim.do
# (first do:  cd {C:/path/to/your/project folder})
quit -sim
vlib work
vmap work work
vcom -2008 stick_pkg.vhd debounce.vhd seg7_display.vhd buzzer_pattern.vhd drop_detect.vhd ultrasonic.vhd adxl345_spi.vhd accel_drop.vhd stick_fsm.vhd blind_stick_top.vhd
vcom -2008 tb_blind_stick.vhd
vsim -voptargs=+acc work.tb_blind_stick

add wave -divider {Inputs}
add wave -label clk        /tb_blind_stick/clk
add wave -label rst_n      /tb_blind_stick/rst_n
add wave -label rst_ext_n  /tb_blind_stick/rst_ext_n
add wave -label sw_on      /tb_blind_stick/sw_on
add wave -label btn_ext_n  /tb_blind_stick/btn_ext_n
add wave -label recover_n  /tb_blind_stick/recover_n
add wave -label touch_in   /tb_blind_stick/touch_in
add wave -label drop_in    /tb_blind_stick/drop_in
add wave -label trig       /tb_blind_stick/trig
add wave -label echo       /tb_blind_stick/echo
add wave -radix unsigned -label dist_cm /tb_blind_stick/dist_cm
add wave -divider {FSM}
add wave -label state      /tb_blind_stick/uut/u_fsm/state
add wave -label msg        /tb_blind_stick/uut/u_fsm/msg
add wave -label obstacle   /tb_blind_stick/uut/obstacle
add wave -label dropped    /tb_blind_stick/uut/dropped
add wave -divider {Outputs}
add wave -label vib        /tb_blind_stick/vib
add wave -label led_obs    /tb_blind_stick/led_obs
add wave -label led_drop   /tb_blind_stick/led_drop
add wave -label buzzer     /tb_blind_stick/buzzer
add wave -divider {7-segment}
add wave -label hex4       /tb_blind_stick/hex4
add wave -label hex3       /tb_blind_stick/hex3
add wave -label hex2       /tb_blind_stick/hex2
add wave -label hex1       /tb_blind_stick/hex1
add wave -label hex0       /tb_blind_stick/hex0

run -all
wave zoom full
