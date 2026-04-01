# Reused from the 100TAI reference design timing baseline:
# - one_input_23112901/.../constrs_1/ai7100_top.xdc
# The reusable subset for operator-only tops is intentionally limited to:
# - board-derived PL reference clock period
# - asynchronous reset false path
#
# Not copied here:
# - PACKAGE_PIN / IOSTANDARD constraints (must be applied at system top)
# - set_input_delay / set_output_delay (not present in the reference project)

if {![info exists clk_period_ns]} {
    # ai7100_top.xdc constrains sys_clk_p to 5.000 ns => 200 MHz.
    set clk_period_ns 5.000
}

if {[llength [get_ports clk]] > 0} {
    create_clock -name clk -period $clk_period_ns -waveform [list 0.0 [expr {$clk_period_ns / 2.0}]] [get_ports clk]
}

if {[llength [get_ports rst_n]] > 0} {
    set_false_path -from [get_ports rst_n]
}

if {[llength [get_ports sys_rst_n]] > 0} {
    set_false_path -from [get_ports sys_rst_n]
}
