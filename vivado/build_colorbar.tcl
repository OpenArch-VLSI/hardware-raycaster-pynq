set part_num "xc7z020clg400-1"
set proj_name "hardware-raycaster-pynq-colorbar"
set proj_dir "./project_colorbar"

create_project $proj_name $proj_dir -part $part_num -force
set_property board_part tul.com.tw:pynq-z2:part0:1.0 [current_project]

# Create PS block design
create_bd_design "ps_subsys"
create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7:5.5 processing_system7_0
apply_bd_automation -rule xilinx.com:bd_rule:processing_system7 -config {make_external "FIXED_IO, DDR" apply_board_preset "1" Master "Enable" Slave "Disable" }  [get_bd_cells processing_system7_0]

create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio:2.0 axi_gpio_0
set_property -dict [list CONFIG.C_GPIO_WIDTH {9} CONFIG.C_ALL_OUTPUTS {1}] [get_bd_cells axi_gpio_0]
apply_bd_automation -rule xilinx.com:bd_rule:axi4 -config { Clk_master {Auto} Clk_slave {Auto} Clk_xbar {Auto} Master {/processing_system7_0/M_AXI_GP0} Slave {/axi_gpio_0/S_AXI} ddr_cas_latency {8} intc_ip {New AXI Interconnect} master_apm {0}}  [get_bd_intf_pins axi_gpio_0/S_AXI]

create_bd_port -dir O -from 8 -to 0 ps_keys_o
connect_bd_net [get_bd_pins /axi_gpio_0/gpio_io_o] [get_bd_ports ps_keys_o]

save_bd_design
set wrapper_path [make_wrapper -files [get_files -norecurse ps_subsys.bd] -top]
add_files -norecurse -force $wrapper_path

# The test-pattern mux follows raycast_top, so its full hierarchy is elaborated.
add_files ../rtl/include/dvi_pkg.svh
set_property file_type SystemVerilog [get_files ../rtl/include/dvi_pkg.svh]
add_files ../rtl/include/fixp_pkg.svh
set_property file_type SystemVerilog [get_files ../rtl/include/fixp_pkg.svh]
add_files ../rtl/include/tex_pkg.svh
set_property file_type SystemVerilog [get_files ../rtl/include/tex_pkg.svh]
add_files ../rtl/dvi/delay.sv
add_files ../rtl/dvi/dvi_sync.sv
add_files ../rtl/dvi/tmds_encoder.sv
add_files ../rtl/dvi/serializer.sv
add_files ../rtl/dvi/ds_buf.sv
add_files ../rtl/dvi/dvi_top.sv
add_files ../rtl/pynq_z2_top.sv
add_files ../rtl/raycast_top.sv
add_files ../rtl/controls.sv
add_files ../rtl/render.sv
add_files ../rtl/dda.sv
add_files ../rtl/newton_inv.sv
add_files ../rtl/column_calc.sv
add_files ../rtl/position.sv
add_files ../rtl/rotation.sv
add_files ../rtl/view_heading.sv
add_files ../rtl/sky_renderer.sv
add_files ../rtl/floor_renderer.sv
add_files ../rtl/debug_overlay.sv
add_files ../rtl/memfiles/map.mem
add_files ../rtl/memfiles/textures.mem
add_files ../rtl/memfiles/recode_lut.mem
add_files ../rtl/memfiles/floor_grass.mem
add_files ../rtl/memfiles/mm_tex8.mem
add_files ../rtl/memfiles/sprite_frames.mem
add_files ../rtl/memfiles/sprite_pal.mem
set_property include_dirs {../rtl/include ../rtl ../rtl/memfiles} [current_fileset]

# Add constraints
add_files -fileset constrs_1 ../constraints/pynq-z2.xdc

# Set top module and select the colour-bar test pattern
set_property top pynq_z2_top [current_fileset]
set_property generic {TEST_PATTERN_MODE=1} [current_fileset]
update_compile_order -fileset sources_1

# Run Synthesis
launch_runs synth_1 -jobs 4
wait_on_run synth_1

# Check for synthesis success
if {[get_property PROGRESS [get_runs synth_1]] != "100%"} {
    puts "ERROR: Synthesis failed"
    exit 1
}

# Run Implementation
launch_runs impl_1 -jobs 4
wait_on_run impl_1

# Check for implementation success
if {[get_property PROGRESS [get_runs impl_1]] != "100%"} {
    puts "ERROR: Implementation failed"
    exit 1
}

# Generate Bitstream
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1

# Generate Reports
open_run impl_1
report_utilization -file $proj_dir/utilization.rpt
report_timing_summary -file $proj_dir/timing_summary.rpt

puts "Build completed successfully!"