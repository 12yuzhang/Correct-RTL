if {![file exists sim/logs]} {
    file mkdir sim/logs
}

transcript file sim/logs/run_yaw_wave_lite.log

do compile_yaw.do

if {![info exists tb_args]} {
    set tb_args {+CASE=B07_center_impulse}
}
if {![info exists auto_quit]} {
    set auto_quit 0
}

if {[catch {eval vsim -voptargs=+acc -wlf sim/logs/yaw_lite.wlf work_yaw.tb_yaw_warp_top $tb_args} msg]} {
    puts stderr $msg
    quit -code 1
}

onerror {quit -code 1}

quietly WaveActivateNextPane {} 0

log sim:/tb_yaw_warp_top/clk
log sim:/tb_yaw_warp_top/rst_n
log sim:/tb_yaw_warp_top/in_valid
log sim:/tb_yaw_warp_top/in_ready
log sim:/tb_yaw_warp_top/in_sof
log sim:/tb_yaw_warp_top/in_eol
log sim:/tb_yaw_warp_top/in_pixel
log sim:/tb_yaw_warp_top/dut/in_fire
log sim:/tb_yaw_warp_top/dut/wr_bank
log sim:/tb_yaw_warp_top/dut/wr_y
log sim:/tb_yaw_warp_top/dut/bank_ready_latched
log sim:/tb_yaw_warp_top/dut/proc_active
log sim:/tb_yaw_warp_top/dut/proc_issue
log sim:/tb_yaw_warp_top/dut/s1_valid
log sim:/tb_yaw_warp_top/dut/coord_x_left
log sim:/tb_yaw_warp_top/dut/coord_y_left
log sim:/tb_yaw_warp_top/dut/w_l_qcoef
log sim:/tb_yaw_warp_top/dut/x_l_q12_12
log sim:/tb_yaw_warp_top/dut/y_l_q12_12
log sim:/tb_yaw_warp_top/dut/valid_l
log sim:/tb_yaw_warp_top/dut/x1_l
log sim:/tb_yaw_warp_top/dut/y1_l
log sim:/tb_yaw_warp_top/dut/dx_l
log sim:/tb_yaw_warp_top/dut/dy_l
log sim:/tb_yaw_warp_top/dut/pix_l00
log sim:/tb_yaw_warp_top/dut/pix_l10
log sim:/tb_yaw_warp_top/dut/pix_l01
log sim:/tb_yaw_warp_top/dut/pix_l11
log sim:/tb_yaw_warp_top/dut/pixel_l_calc
log sim:/tb_yaw_warp_top/dut/coord_x_right
log sim:/tb_yaw_warp_top/dut/coord_y_right
log sim:/tb_yaw_warp_top/dut/w_r_qcoef
log sim:/tb_yaw_warp_top/dut/x_r_q12_12
log sim:/tb_yaw_warp_top/dut/y_r_q12_12
log sim:/tb_yaw_warp_top/dut/valid_r
log sim:/tb_yaw_warp_top/dut/x1_r
log sim:/tb_yaw_warp_top/dut/y1_r
log sim:/tb_yaw_warp_top/dut/dx_r
log sim:/tb_yaw_warp_top/dut/dy_r
log sim:/tb_yaw_warp_top/dut/pix_r00
log sim:/tb_yaw_warp_top/dut/pix_r10
log sim:/tb_yaw_warp_top/dut/pix_r01
log sim:/tb_yaw_warp_top/dut/pix_r11
log sim:/tb_yaw_warp_top/dut/pixel_r_calc
log sim:/tb_yaw_warp_top/out_valid
log sim:/tb_yaw_warp_top/out_sof
log sim:/tb_yaw_warp_top/out_eol
log sim:/tb_yaw_warp_top/out_eof
log sim:/tb_yaw_warp_top/out_x
log sim:/tb_yaw_warp_top/out_y
log sim:/tb_yaw_warp_top/out_pixel_valid_left
log sim:/tb_yaw_warp_top/out_pixel_valid_right
log sim:/tb_yaw_warp_top/out_pixel_left
log sim:/tb_yaw_warp_top/out_pixel_right

add wave -noupdate -divider {Input}
add wave -radix unsigned sim:/tb_yaw_warp_top/clk
add wave -radix unsigned sim:/tb_yaw_warp_top/rst_n
add wave -radix unsigned sim:/tb_yaw_warp_top/in_valid
add wave -radix unsigned sim:/tb_yaw_warp_top/in_ready
add wave -radix unsigned sim:/tb_yaw_warp_top/in_sof
add wave -radix unsigned sim:/tb_yaw_warp_top/in_eol
add wave -radix unsigned sim:/tb_yaw_warp_top/in_pixel
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/in_fire
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/wr_bank
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/wr_y

add wave -noupdate -divider {Process}
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/bank_ready_latched
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/proc_active
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/proc_issue
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/s1_valid

add wave -noupdate -divider {Left Warp}
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/coord_x_left
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/coord_y_left
add wave -radix decimal sim:/tb_yaw_warp_top/dut/w_l_qcoef
add wave -radix decimal sim:/tb_yaw_warp_top/dut/x_l_q12_12
add wave -radix decimal sim:/tb_yaw_warp_top/dut/y_l_q12_12
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/valid_l
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/x1_l
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/y1_l
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/dx_l
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/dy_l
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/pix_l00
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/pix_l10
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/pix_l01
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/pix_l11
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/pixel_l_calc

add wave -noupdate -divider {Right Warp}
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/coord_x_right
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/coord_y_right
add wave -radix decimal sim:/tb_yaw_warp_top/dut/w_r_qcoef
add wave -radix decimal sim:/tb_yaw_warp_top/dut/x_r_q12_12
add wave -radix decimal sim:/tb_yaw_warp_top/dut/y_r_q12_12
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/valid_r
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/x1_r
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/y1_r
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/dx_r
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/dy_r
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/pix_r00
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/pix_r10
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/pix_r01
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/pix_r11
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/pixel_r_calc

add wave -noupdate -divider {Output}
add wave -radix unsigned sim:/tb_yaw_warp_top/out_valid
add wave -radix unsigned sim:/tb_yaw_warp_top/out_sof
add wave -radix unsigned sim:/tb_yaw_warp_top/out_eol
add wave -radix unsigned sim:/tb_yaw_warp_top/out_eof
add wave -radix unsigned sim:/tb_yaw_warp_top/out_x
add wave -radix unsigned sim:/tb_yaw_warp_top/out_y
add wave -radix unsigned sim:/tb_yaw_warp_top/out_pixel_valid_left
add wave -radix unsigned sim:/tb_yaw_warp_top/out_pixel_valid_right
add wave -radix unsigned sim:/tb_yaw_warp_top/out_pixel_left
add wave -radix unsigned sim:/tb_yaw_warp_top/out_pixel_right

if {[catch {configure wave -namecolwidth 240}]} {}
if {[catch {configure wave -valuecolwidth 110}]} {}
if {[catch {TreeUpdate [SetDefaultTree] }]} {}
if {[catch {update}]} {}

run -all
if {[catch {wave zoom full}]} {}

if {$auto_quit} {
    quit -f
}
