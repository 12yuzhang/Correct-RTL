if {![file exists sim/logs]} {
    file mkdir sim/logs
}

transcript file sim/logs/run_yaw_wave_stream.log

do compile_yaw.do

if {![info exists tb_args]} {
    set tb_args {+CASE=T23_gap8_long_bubble_stress}
}
if {![info exists auto_quit]} {
    set auto_quit 0
}

if {[catch {eval vsim -voptargs=+acc -wlf sim/logs/yaw_stream.wlf work_yaw.tb_yaw_warp_top $tb_args} msg]} {
    puts stderr $msg
    quit -code 1
}

onerror {quit -code 1}

quietly WaveActivateNextPane {} 0

add wave -noupdate -divider {Input Flow}
add wave -radix unsigned sim:/tb_yaw_warp_top/clk
add wave -radix unsigned sim:/tb_yaw_warp_top/rst_n
add wave -radix unsigned sim:/tb_yaw_warp_top/in_valid
add wave -radix unsigned sim:/tb_yaw_warp_top/in_ready
add wave -radix unsigned sim:/tb_yaw_warp_top/in_sof
add wave -radix unsigned sim:/tb_yaw_warp_top/in_eol
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/in_fire
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/write_active
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/wr_bank
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/wr_x
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/wr_y

add wave -noupdate -divider {Bank Status}
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/bank_ready
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/bank_ready_latched
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/bank_proc_started
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/bank_write_done
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/bank_lines_complete0
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/bank_lines_complete1

add wave -noupdate -divider {Process Flow}
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/proc_active
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/proc_bank
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/proc_issue
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/proc_row_ready
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/frame_in_count
add wave -radix unsigned sim:/tb_yaw_warp_top/dut/frame_out_count

add wave -noupdate -divider {Output Flow}
add wave -radix unsigned sim:/tb_yaw_warp_top/out_valid
add wave -radix unsigned sim:/tb_yaw_warp_top/out_sof
add wave -radix unsigned sim:/tb_yaw_warp_top/out_eol
add wave -radix unsigned sim:/tb_yaw_warp_top/out_eof
add wave -radix unsigned sim:/tb_yaw_warp_top/out_x
add wave -radix unsigned sim:/tb_yaw_warp_top/out_y
add wave -radix unsigned sim:/tb_yaw_warp_top/out_pixel_valid_left
add wave -radix unsigned sim:/tb_yaw_warp_top/out_pixel_valid_right

configure wave -namecolwidth 240
configure wave -valuecolwidth 110
TreeUpdate [SetDefaultTree]
update

run -all

if {$auto_quit} {
    quit -f
}
