# Run from Vivado Tcl Console: source {C:/path/arty_a7_2048/scripts/create_project.tcl}
set project_root [file normalize [file join [file dirname [info script]] ..]]
if {![info exists project_dir]} {
    set project_dir [file join $project_root build vivado]
}
create_project -force arty_2048 $project_dir -part xc7a35ticsg324-1L
set_property target_language Verilog [current_project]
add_files -norecurse [glob [file join $project_root rtl *.v]]
add_files -fileset constrs_1 -norecurse [file join $project_root constraints arty_a7_35t_pmod_vga.xdc]
add_files -fileset sim_1 -norecurse [glob [file join $project_root sim tb_*.v]]
set_property top arty_2048_top [get_filesets sources_1]
set_property top tb_top [get_filesets sim_1]
set_property verilog_define {SIMULATION} [get_filesets sim_1]
set_property xsim.simulate.runtime {all} [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "Project created: $project_dir/arty_2048.xpr"
