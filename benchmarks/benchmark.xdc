create_clock -name cordic_clk -period 10.000 [get_ports clk]
set_property HD.CLK_SRC BUFGCTRL_X0Y0 [get_ports clk]

# Same ideal synchronous boundary budget for every core.
set_input_delay  -clock cordic_clk 0.000 [get_ports {rst in_valid angle[*]}]
set_output_delay -clock cordic_clk 0.000 [get_ports {in_ready out_valid cos_out[*] sin_out[*]}]
