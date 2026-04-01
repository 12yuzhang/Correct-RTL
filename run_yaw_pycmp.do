if {![file exists sim/logs]} {
    file mkdir sim/logs
}

transcript file sim/logs/run_yaw_pycmp.log

do compile_yaw_pycmp.do

if {![info exists tb_args]} {
    set tb_args ""
}
if {![info exists auto_quit]} {
    set auto_quit 0
}

if {[catch {eval vsim -voptargs=+acc -wlf sim/logs/yaw_pycmp.wlf work_yaw_pycmp.tb_yaw_warp_pycmp $tb_args} msg]} {
    puts stderr $msg
    quit -code 1
}

onerror {quit -code 1}

quietly WaveActivateNextPane {} 0

add wave -noupdate -divider {Input}
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/clk
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/rst_n
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/in_valid
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/in_ready
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/in_sof
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/in_eol
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/in_pixel

add wave -noupdate -divider {Warp}
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/dut/proc_active
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/dut/proc_issue
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/dut/coord_x_left
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/dut/coord_y_left
add wave -radix decimal sim:/tb_yaw_warp_pycmp/dut/x_l_q12_12
add wave -radix decimal sim:/tb_yaw_warp_pycmp/dut/y_l_q12_12
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/dut/valid_l
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/dut/coord_x_right
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/dut/coord_y_right
add wave -radix decimal sim:/tb_yaw_warp_pycmp/dut/x_r_q12_12
add wave -radix decimal sim:/tb_yaw_warp_pycmp/dut/y_r_q12_12
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/dut/valid_r

add wave -noupdate -divider {Output}
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/out_valid
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/out_sof
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/out_eol
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/out_eof
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/out_x
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/out_y
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/out_pixel_valid_left
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/out_pixel_valid_right
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/out_pixel_left
add wave -radix unsigned sim:/tb_yaw_warp_pycmp/out_pixel_right

if {[catch {configure wave -namecolwidth 240}]} {}
if {[catch {configure wave -valuecolwidth 110}]} {}
if {[catch {TreeUpdate [SetDefaultTree] }]} {}
if {[catch {update}]} {}

run -all
if {[catch {wave zoom full}]} {}

if {$auto_quit} {
    quit -f
}
