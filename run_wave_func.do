if {![file exists sim/logs]} {
    file mkdir sim/logs
}

transcript file sim/logs/run_wave_func.log

do compile.do

if {![info exists tb_args]} {
    set tb_args {+CASE=REF_mixed_composite}
}
if {![info exists auto_quit]} {
    set auto_quit 0
}

if {[catch {eval vsim -voptargs=+acc -wlf sim/logs/rot2d_func.wlf work.tb_rot2d_top $tb_args} msg]} {
    puts stderr $msg
    quit -code 1
}

onerror {quit -code 1}

quietly WaveActivateNextPane {} 0

log sim:/tb_rot2d_top/clk
log sim:/tb_rot2d_top/rst_n
log sim:/tb_rot2d_top/in_valid
log sim:/tb_rot2d_top/in_ready
log sim:/tb_rot2d_top/in_sof
log sim:/tb_rot2d_top/in_pixel
log sim:/tb_rot2d_top/dut/in_fire
log sim:/tb_rot2d_top/dut/wr_bank
log sim:/tb_rot2d_top/dut/wr_x
log sim:/tb_rot2d_top/dut/wr_y
log sim:/tb_rot2d_top/dut/wr_line_mod
log sim:/tb_rot2d_top/dut/bank_ready_latched
log sim:/tb_rot2d_top/dut/bank_proc_started
log sim:/tb_rot2d_top/dut/bank_write_done
log sim:/tb_rot2d_top/dut/bank_lines_complete0
log sim:/tb_rot2d_top/dut/bank_lines_complete1
log sim:/tb_rot2d_top/dut/frame_in_count
log sim:/tb_rot2d_top/dut/frame_out_count
log sim:/tb_rot2d_top/dut/proc_active
log sim:/tb_rot2d_top/dut/proc_warmup
log sim:/tb_rot2d_top/dut/proc_bank
log sim:/tb_rot2d_top/dut/proc_count
log sim:/tb_rot2d_top/dut/coord_start
log sim:/tb_rot2d_top/dut/proc_row_ready
log sim:/tb_rot2d_top/dut/proc_issue
log sim:/tb_rot2d_top/dut/s1_valid
log sim:/tb_rot2d_top/dut/s1_frame_start
log sim:/tb_rot2d_top/dut/s1_frame_end
log sim:/tb_rot2d_top/dut/s1_bank
log sim:/tb_rot2d_top/dut/s1_x
log sim:/tb_rot2d_top/dut/s1_y

log sim:/tb_rot2d_top/dut/coord_x_p
log sim:/tb_rot2d_top/dut/coord_y_p
log sim:/tb_rot2d_top/dut/x_p_q12_12
log sim:/tb_rot2d_top/dut/y_p_q12_12
log sim:/tb_rot2d_top/dut/valid_p
log sim:/tb_rot2d_top/dut/x1_p
log sim:/tb_rot2d_top/dut/y1_p
log sim:/tb_rot2d_top/dut/x2_p
log sim:/tb_rot2d_top/dut/y2_p
log sim:/tb_rot2d_top/dut/dx_p
log sim:/tb_rot2d_top/dut/dy_p
log sim:/tb_rot2d_top/dut/addr_p00
log sim:/tb_rot2d_top/dut/addr_p10
log sim:/tb_rot2d_top/dut/addr_p01
log sim:/tb_rot2d_top/dut/addr_p11
log sim:/tb_rot2d_top/dut/pix_p00
log sim:/tb_rot2d_top/dut/pix_p10
log sim:/tb_rot2d_top/dut/pix_p01
log sim:/tb_rot2d_top/dut/pix_p11
log sim:/tb_rot2d_top/dut/s1_valid_p
log sim:/tb_rot2d_top/dut/s1_dx_p
log sim:/tb_rot2d_top/dut/s1_dy_p
log sim:/tb_rot2d_top/dut/pixel_p_calc

log sim:/tb_rot2d_top/dut/coord_x_n
log sim:/tb_rot2d_top/dut/coord_y_n
log sim:/tb_rot2d_top/dut/x_n_q12_12
log sim:/tb_rot2d_top/dut/y_n_q12_12
log sim:/tb_rot2d_top/dut/valid_n
log sim:/tb_rot2d_top/dut/x1_n
log sim:/tb_rot2d_top/dut/y1_n
log sim:/tb_rot2d_top/dut/x2_n
log sim:/tb_rot2d_top/dut/y2_n
log sim:/tb_rot2d_top/dut/dx_n
log sim:/tb_rot2d_top/dut/dy_n
log sim:/tb_rot2d_top/dut/addr_n00
log sim:/tb_rot2d_top/dut/addr_n10
log sim:/tb_rot2d_top/dut/addr_n01
log sim:/tb_rot2d_top/dut/addr_n11
log sim:/tb_rot2d_top/dut/pix_n00
log sim:/tb_rot2d_top/dut/pix_n10
log sim:/tb_rot2d_top/dut/pix_n01
log sim:/tb_rot2d_top/dut/pix_n11
log sim:/tb_rot2d_top/dut/s1_valid_n
log sim:/tb_rot2d_top/dut/s1_dx_n
log sim:/tb_rot2d_top/dut/s1_dy_n
log sim:/tb_rot2d_top/dut/pixel_n_calc

log sim:/tb_rot2d_top/out_valid
log sim:/tb_rot2d_top/out_frame_start
log sim:/tb_rot2d_top/out_frame_end
log sim:/tb_rot2d_top/out_x
log sim:/tb_rot2d_top/out_y
log sim:/tb_rot2d_top/out_pixel_valid_p2
log sim:/tb_rot2d_top/out_pixel_valid_n2
log sim:/tb_rot2d_top/out_pixel_p2
log sim:/tb_rot2d_top/out_pixel_n2

add wave -noupdate -divider {Input}
add wave -radix unsigned sim:/tb_rot2d_top/clk
add wave -radix unsigned sim:/tb_rot2d_top/rst_n
add wave -radix unsigned sim:/tb_rot2d_top/in_valid
add wave -radix unsigned sim:/tb_rot2d_top/in_ready
add wave -radix unsigned sim:/tb_rot2d_top/in_sof
add wave -radix unsigned sim:/tb_rot2d_top/in_pixel
add wave -radix unsigned sim:/tb_rot2d_top/dut/in_fire
add wave -radix binary sim:/tb_rot2d_top/dut/wr_bank
add wave -radix unsigned sim:/tb_rot2d_top/dut/wr_x
add wave -radix unsigned sim:/tb_rot2d_top/dut/wr_y
add wave -radix unsigned sim:/tb_rot2d_top/dut/wr_line_mod

add wave -noupdate -divider {Bank State}
add wave -radix binary sim:/tb_rot2d_top/dut/bank_ready_latched
add wave -radix binary sim:/tb_rot2d_top/dut/bank_proc_started
add wave -radix binary sim:/tb_rot2d_top/dut/bank_write_done
add wave -radix unsigned sim:/tb_rot2d_top/dut/bank_lines_complete0
add wave -radix unsigned sim:/tb_rot2d_top/dut/bank_lines_complete1
add wave -radix unsigned sim:/tb_rot2d_top/dut/frame_in_count
add wave -radix unsigned sim:/tb_rot2d_top/dut/frame_out_count

add wave -noupdate -divider {Process}
add wave -radix unsigned sim:/tb_rot2d_top/dut/proc_active
add wave -radix unsigned sim:/tb_rot2d_top/dut/proc_warmup
add wave -radix binary sim:/tb_rot2d_top/dut/proc_bank
add wave -radix unsigned sim:/tb_rot2d_top/dut/proc_count
add wave -radix unsigned sim:/tb_rot2d_top/dut/coord_start
add wave -radix unsigned sim:/tb_rot2d_top/dut/proc_row_ready
add wave -radix unsigned sim:/tb_rot2d_top/dut/proc_issue
add wave -radix unsigned sim:/tb_rot2d_top/dut/s1_valid
add wave -radix unsigned sim:/tb_rot2d_top/dut/s1_frame_start
add wave -radix unsigned sim:/tb_rot2d_top/dut/s1_frame_end
add wave -radix binary sim:/tb_rot2d_top/dut/s1_bank
add wave -radix unsigned sim:/tb_rot2d_top/dut/s1_x
add wave -radix unsigned sim:/tb_rot2d_top/dut/s1_y

add wave -noupdate -divider {Plus 2deg}
add wave -radix unsigned sim:/tb_rot2d_top/dut/coord_x_p
add wave -radix unsigned sim:/tb_rot2d_top/dut/coord_y_p
add wave -radix decimal sim:/tb_rot2d_top/dut/x_p_q12_12
add wave -radix decimal sim:/tb_rot2d_top/dut/y_p_q12_12
add wave -radix unsigned sim:/tb_rot2d_top/dut/valid_p
add wave -radix unsigned sim:/tb_rot2d_top/dut/x1_p
add wave -radix unsigned sim:/tb_rot2d_top/dut/y1_p
add wave -radix unsigned sim:/tb_rot2d_top/dut/x2_p
add wave -radix unsigned sim:/tb_rot2d_top/dut/y2_p
add wave -radix unsigned sim:/tb_rot2d_top/dut/dx_p
add wave -radix unsigned sim:/tb_rot2d_top/dut/dy_p
add wave -radix unsigned sim:/tb_rot2d_top/dut/addr_p00
add wave -radix unsigned sim:/tb_rot2d_top/dut/addr_p10
add wave -radix unsigned sim:/tb_rot2d_top/dut/addr_p01
add wave -radix unsigned sim:/tb_rot2d_top/dut/addr_p11
add wave -radix unsigned sim:/tb_rot2d_top/dut/pix_p00
add wave -radix unsigned sim:/tb_rot2d_top/dut/pix_p10
add wave -radix unsigned sim:/tb_rot2d_top/dut/pix_p01
add wave -radix unsigned sim:/tb_rot2d_top/dut/pix_p11
add wave -radix unsigned sim:/tb_rot2d_top/dut/s1_valid_p
add wave -radix unsigned sim:/tb_rot2d_top/dut/s1_dx_p
add wave -radix unsigned sim:/tb_rot2d_top/dut/s1_dy_p
add wave -radix unsigned sim:/tb_rot2d_top/dut/pixel_p_calc

add wave -noupdate -divider {Minus 2deg}
add wave -radix unsigned sim:/tb_rot2d_top/dut/coord_x_n
add wave -radix unsigned sim:/tb_rot2d_top/dut/coord_y_n
add wave -radix decimal sim:/tb_rot2d_top/dut/x_n_q12_12
add wave -radix decimal sim:/tb_rot2d_top/dut/y_n_q12_12
add wave -radix unsigned sim:/tb_rot2d_top/dut/valid_n
add wave -radix unsigned sim:/tb_rot2d_top/dut/x1_n
add wave -radix unsigned sim:/tb_rot2d_top/dut/y1_n
add wave -radix unsigned sim:/tb_rot2d_top/dut/x2_n
add wave -radix unsigned sim:/tb_rot2d_top/dut/y2_n
add wave -radix unsigned sim:/tb_rot2d_top/dut/dx_n
add wave -radix unsigned sim:/tb_rot2d_top/dut/dy_n
add wave -radix unsigned sim:/tb_rot2d_top/dut/addr_n00
add wave -radix unsigned sim:/tb_rot2d_top/dut/addr_n10
add wave -radix unsigned sim:/tb_rot2d_top/dut/addr_n01
add wave -radix unsigned sim:/tb_rot2d_top/dut/addr_n11
add wave -radix unsigned sim:/tb_rot2d_top/dut/pix_n00
add wave -radix unsigned sim:/tb_rot2d_top/dut/pix_n10
add wave -radix unsigned sim:/tb_rot2d_top/dut/pix_n01
add wave -radix unsigned sim:/tb_rot2d_top/dut/pix_n11
add wave -radix unsigned sim:/tb_rot2d_top/dut/s1_valid_n
add wave -radix unsigned sim:/tb_rot2d_top/dut/s1_dx_n
add wave -radix unsigned sim:/tb_rot2d_top/dut/s1_dy_n
add wave -radix unsigned sim:/tb_rot2d_top/dut/pixel_n_calc

add wave -noupdate -divider {Output}
add wave -radix unsigned sim:/tb_rot2d_top/out_valid
add wave -radix unsigned sim:/tb_rot2d_top/out_frame_start
add wave -radix unsigned sim:/tb_rot2d_top/out_frame_end
add wave -radix unsigned sim:/tb_rot2d_top/out_x
add wave -radix unsigned sim:/tb_rot2d_top/out_y
add wave -radix unsigned sim:/tb_rot2d_top/out_pixel_valid_p2
add wave -radix unsigned sim:/tb_rot2d_top/out_pixel_valid_n2
add wave -radix unsigned sim:/tb_rot2d_top/out_pixel_p2
add wave -radix unsigned sim:/tb_rot2d_top/out_pixel_n2

configure wave -namecolwidth 240
configure wave -valuecolwidth 100
TreeUpdate [SetDefaultTree]
WaveRestoreCursors {{Cursor 1} {0 ps} 0}
update

run -all

catch {wave zoom range 307000ns 308000ns}

if {$auto_quit} {
    quit -f
}
