# Genus synthesis of one core variant.
# Environment: CORE (variant name), PERIOD (ns), BUNDLES, LIB (see env.csh.example).
# Writes genus_out/ (reports, netlist, SDC) and stages.txt in the current directory.
set sf [open stages.txt w]
proc note {m} { global sf; puts $sf $m; flush $sf; puts $m }
proc stage {name script} {
    note "=== STAGE $name"
    if {[catch {uplevel #0 $script} err]} { note "STAGE_FAILED $name : $err"; return 0 }
    note "STAGE_DONE $name"
    return 1
}
set core   $::env(CORE)
set period $::env(PERIOD)
set bundle $::env(BUNDLES)/$core
set lib    $::env(LIB)
file mkdir genus_out
note "CORE $core PERIOD $period BUNDLE $bundle LIB $lib"

set fh [open $bundle/top.txt r];   set top [string trim [read $fh]]; close $fh
set fh [open $bundle/files.txt r]; set flist {}
foreach l [split [read $fh] "\n"] { if {[string trim $l] ne ""} { lappend flist $bundle/rtl/[string trim $l] } }
close $fh
note "TOP $top ; [llength $flist] source files"

# SYNTHESIS is not predefined here; define it in a first file of the compile unit
set fh [open genus_out/00_defs.sv w]; puts $fh "`define SYNTHESIS"; close $fh
set flist [concat [list [file normalize genus_out/00_defs.sv]] $flist]

array set clkport {pico clk ibex clk_i hazard3 clk cv32e40p clk_i scr1 clk cve2 clk_i}

stage setup {
    set_db library $lib
    set_db init_hdl_search_path [list $bundle/rtl]
    catch {set_db hdl_error_on_blackbox true}
    catch {set_db syn_generic_effort medium}
    catch {set_db syn_map_effort medium}
    catch {set_db syn_opt_effort medium}
}
stage read {
    read_hdl -sv $flist
}
stage elaborate {
    elaborate $top
    check_design -unresolved
}
stage constraints {
    set cp $clkport([lindex [split $core _] 0])
    set fh [open genus_out/$core.sdc w]
    puts $fh "create_clock -name clk -period $period \[get_ports $cp\]"
    set d [expr {0.3 * $period}]
    puts $fh "set_input_delay $d -clock clk \[remove_from_collection \[all_inputs\] \[get_ports $cp\]\]"
    puts $fh "set_output_delay $d -clock clk \[all_outputs\]"
    puts $fh "set_load 0.02 \[all_outputs\]"
    close $fh
    read_sdc genus_out/$core.sdc
}
stage synth {
    syn_generic
    syn_map
    syn_opt
}
stage reports {
    catch {report_area            > genus_out/area.rpt}
    catch {report_power           > genus_out/power.rpt}
    catch {report_timing          > genus_out/timing.rpt}
    catch {report_gates           > genus_out/gates.rpt}
    catch {report_area -depth 3   > genus_out/area_hier.rpt}
    catch {report_qor             > genus_out/qor.rpt}
    catch {report_clock_gating    > genus_out/clock_gating.rpt}
    # worst path per path type: internal (reg-reg) vs. through the memory ports
    catch {report_timing -from [all_registers] -to [all_registers] > genus_out/timing_r2r.rpt}
    catch {report_timing -from [all_inputs]    -to [all_registers] > genus_out/timing_i2r.rpt}
    catch {report_timing -from [all_registers] -to [all_outputs]   > genus_out/timing_r2o.rpt}
    catch {report_timing -from [all_inputs]    -to [all_outputs]   > genus_out/timing_i2o.rpt}
}
stage netlist {
    write_hdl > genus_out/${core}_netlist.v
    write_sdc > genus_out/${core}_out.sdc
}
note "FINISHED"
close $sf
exit
