# Usage: vivado -mode batch -source scripts/build_nexys4.tcl -tclargs BUILD_DIR
if {$argc != 1} {
    error "Provide the output directory as the only -tclargs argument"
}
set root [file normalize [file join [file dirname [info script]] ..]]
set build_dir [file normalize [lindex $argv 0]]
file mkdir $build_dir

set rtl_dir [file join $root rtl]
foreach module {cordic_angle_reduce cordic_output_restore cordic_iterative cordic_debounce cordic_decimal_format cordic_uart_angle cordic_nexys4} {
    read_verilog [file join $rtl_dir $module.v]
}
read_xdc [file join $root constraints cordic_nexys4.xdc]

synth_design -top cordic_nexys4 -part xc7a100tcsg324-1 -include_dirs [list $rtl_dir]
opt_design
place_design
route_design

report_timing_summary -file [file join $build_dir timing.rpt]
report_utilization -file [file join $build_dir utilization.rpt]
report_drc -file [file join $build_dir drc.rpt]

set setup_path [get_timing_paths -delay_type max -max_paths 1]
set hold_path [get_timing_paths -delay_type min -max_paths 1]
if {[llength $setup_path] != 1 || [llength $hold_path] != 1} {
    error "No timed setup or hold path found"
}
set setup_slack [get_property SLACK $setup_path]
set hold_slack [get_property SLACK $hold_path]
puts "100 MHz post-route slack: setup $setup_slack ns, hold $hold_slack ns"
if {$setup_slack < 0.0 || $hold_slack < 0.0} {
    error "Post-route timing failed. See timing.rpt"
}

write_bitstream -force [file join $build_dir cordic_nexys4.bit]
