if {![file exists sim/logs]} {
    file mkdir sim/logs
}

transcript file sim/logs/compile_yaw_pycmp.log

if {![file exists sim/work_yaw_pycmp]} {
    vlib sim/work_yaw_pycmp
}
vmap work_yaw_pycmp sim/work_yaw_pycmp

set rtl_files [list \
    rtl/line_buffer_port.v \
    rtl/line_buffer_bank.v \
    rtl/border_mask_gen.v \
    rtl/sample_fetch.v \
    rtl/bilinear_core.v \
    rtl/line_buffer_mgr.v \
    rtl/fixed_recip_or_div.v \
    rtl/yaw_homo_coord_gen.v \
    rtl/yaw_warp_top.v \
    sim/tb/tb_yaw_warp_pycmp.sv \
]

if {[catch {eval vlog -sv +define+SIM_GENERIC_LINEBUF -work work_yaw_pycmp $rtl_files} msg]} {
    puts stderr $msg
    quit -code 1
}

puts "compile_yaw_pycmp.do: compilation completed"
