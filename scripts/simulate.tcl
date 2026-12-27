# vivado -mode batch -source scripts/simulate.tcl
set project_dir [file normalize [file join [file dirname [info script]] .. build simulation]]
source [file join [file dirname [info script]] create_project.tcl]
foreach test {tb_move_2048 tb_game_2048 tb_vga_timing tb_renderer_2048 tb_top} {
    puts "Running $test"
    set_property top $test [get_filesets sim_1]
    launch_simulation -simset sim_1 -mode behavioral
    # create_project sets runtime=all. $fatal can return a zero process exit code;
    # require the bench to reach its explicit success flag before accepting it.
    set passed [get_value -radix unsigned /$test/test_passed]
    close_sim
    if {$passed ne "1"} { error "Simulation failed: $test" }
}
puts "PASS all five simulation suites"
