# vivado -mode batch -source build_core.tcl -tclargs REPOSITORY CORE OUTPUT_DIR ?XDC?
if {$argc ni {3 4}} {
    error "Expected REPOSITORY CORE OUTPUT_DIR and optionally XDC"
}
lassign $argv repository core output constraints
if {$constraints eq ""} {
    set constraints [file join [file dirname [info script]] benchmark.xdc]
}
set rtl [file join [file normalize $repository] rtl]
set output [file normalize $output]
file mkdir $output

foreach module {cordic_angle_reduce cordic_output_restore cordic_stage cordic_unrolled cordic_iterative cordic_unrolled_reg cordic_pipelined} {
    read_verilog [file join $rtl $module.v]
}
read_xdc $constraints

synth_design -top $core -part xc7a100tcsg324-1 -mode out_of_context -include_dirs [list $rtl] -generic ITERATIONS=16
opt_design
place_design
route_design

report_utilization -file [file join $output utilization.rpt]
report_timing_summary -delay_type min_max -check_timing_verbose -max_paths 3 -file [file join $output timing.rpt]
report_route_status -file [file join $output route-status.rpt]

set setup [get_timing_paths -delay_type max -max_paths 1]
set hold [get_timing_paths -delay_type min -max_paths 1]
if {[llength $setup] != 1 || [llength $hold] != 1} {
    error "Expected a timed setup and hold path"
}
set result [open [file join $output slack.tsv] w]
puts $result "core\tsetup_ns\thold_ns"
puts $result "$core\t[get_property SLACK $setup]\t[get_property SLACK $hold]"
close $result

# Boundary ports are not placed. Measure the routed register paths separately.
set registers [all_registers -clock [get_clocks cordic_clk]]
report_timing -from $registers -to $registers -delay_type min_max -max_paths 3 -file [file join $output register-timing.rpt]
set internal_setup [get_timing_paths -from $registers -to $registers -delay_type max -max_paths 1]
set internal_hold [get_timing_paths -from $registers -to $registers -delay_type min -max_paths 1]
if {[llength $internal_setup] != 1 || [llength $internal_hold] != 1} {
    error "Expected a timed setup and hold path between registers"
}
set result [open [file join $output register-slack.tsv] w]
puts $result "core\tsetup_ns\thold_ns"
puts $result "$core\t[get_property SLACK $internal_setup]\t[get_property SLACK $internal_hold]"
close $result
