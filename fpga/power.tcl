# Activity-based power of a routed FPGA design: post-implementation functional simulation of the
# routed netlist (so net names match), program run at the implementation clock, switching activity
# recorded between the program's start and stop cycle-counter reads, then report_power with it.
#   fpga_power <variant> <period_ns> <program.hex>
proc fpga_power {core period hex} {
    global kit outroot part
    set base [lindex [split $core _] 0]
    set out [file join $outroot ${core}_$period]
    set dcp [file join $out routed.dcp]
    if {![file exists $dcp]} { error "missing $dcp" }
    set rtl [file join $kit build fpga $core rtl]
    set net  [file join $out funcsim.v]
    set saif [file join $out activity_net.saif]
    set tb   [file join $kit sim tb tb_$base.sv]
    close_project -quiet
    open_checkpoint $dcp
    write_verilog -mode funcsim -force $net
    close_design
    set pdir [file join $kit build fpga_sim $core]
    file delete -force $pdir
    puts "=== POWER $core: simulating the routed netlist"
    create_project -force simn_$core $pdir -part $part
    add_files -fileset sim_1 [list $net $tb]
    set_property include_dirs [list $rtl] [get_filesets sim_1]
    set_property verilog_define [list GLSIM HALFP=[expr {$period / 2.0}]] [get_filesets sim_1]
    set_property top tb [get_filesets sim_1]
    set_property top_lib xil_defaultlib [get_filesets sim_1]
    set_property -name {xsim.simulate.runtime} -value {0ns} -objects [get_filesets sim_1]
    set_property -name {xsim.simulate.xsim.more_options} -value "-testplusarg hex=$hex" -objects [get_filesets sim_1]
    if {[catch {launch_simulation} err]} {
        # copy the simulator logs next to the results
        set logdir [file join $out simlogs]
        file mkdir $logdir
        foreach f [glob -nocomplain -directory $pdir -types f */*/*/*/*.log */*/*/*/*/*.log] { catch {file copy -force $f $logdir} }
        error "launch_simulation failed (logs copied to $logdir): $err"
    }
    run all
    puts "=== POWER $core: reached CoreMark start, recording activity"
    open_saif $saif
    log_saif [get_objects -r /tb/dut/*]
    run all
    close_saif
    puts "=== POWER $core: reached CoreMark stop"
    close_sim -force
    close_project
    open_checkpoint $dcp
    read_saif -strip_path tb/dut $saif
    report_power -file [file join $out power_netsaif.rpt]
    set_units -power W
    set p [report_power -return_string]
    set dyn  [grab $p {\|\s*Dynamic \(W\)\s*\|\s*([\d.]+)}]
    set tot  [grab $p {\|\s*Total On-Chip Power \(W\)\s*\|\s*([\d.]+)}]
    set conf [grab $p {\|\s*Confidence Level\s*\|\s*(\S+)}]
    set match ""
    regexp {Design Nets Matched\s*\|\s*([^|]+)\|} $p -> match
    set csv [file join $outroot fpga_power.csv]
    set new [expr {![file exists $csv]}]
    set fh [open $csv a]
    if {$new} { puts $fh "core,period_ns,power_dynamic_w,power_total_w,confidence,nets_matched" }
    puts $fh "$core,$period,$dyn,$tot,$conf,[string trim $match]"
    close $fh
    puts "=== POWER RESULT $core: dynamic $dyn W, confidence $conf, nets matched [string trim $match]"
    close_design
}
