if {![file exists sim/logs]} {
    file mkdir sim/logs
}

transcript file sim/logs/compile.log

if {![file exists sim/work]} {
    vlib sim/work
}
vmap work sim/work

set rtl_files [list \
    rtl/line_buffer_port.v \
    rtl/line_buffer_bank.v \
    rtl/rot_coord_gen.v \
    rtl/border_mask_gen.v \
    rtl/sample_fetch.v \
    rtl/bilinear_core.v \
    rtl/line_buffer_mgr.v \
    rtl/rot2d_top.v \
    sim/tb/tb_rot2d_top.sv \
]

if {[catch {eval vlog -sv +define+SIM_GENERIC_LINEBUF -work work $rtl_files} msg]} {
    puts stderr $msg
    quit -code 1
}

puts "compile.do: compilation completed"
