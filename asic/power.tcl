# Power of a restored routed design with per-net activity (from tools/saif2tcl.py).
# Environment: CORE, ACT_TCL, BUNDLES. Run inside the run's innovus/ directory.
set core $::env(CORE)
set out [open power2_summary.txt w]
proc say {m} { global out; puts $out $m; flush $out; puts $m }
proc grab_rpt {f} {
    set r {}
    if {[catch {set fh [open $f r]; set t [read $fh]; close $fh}]} { return $r }
    foreach k {"Total Internal Power" "Total Switching Power" "Total Leakage Power" "Total Power"} {
        if {[regexp "$k:\\s*(\\S+)" $t -> v]} { lappend r "$k=$v" }
    }
    if {[regexp {\nclk\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+)} $t -> ci cs cl ct]} { lappend r "clock_tree_total=$ct" }
    return $r
}
set fh [open $::env(BUNDLES)/$core/top.txt r]; set top [string trim [read $fh]]; close $fh
restoreDesign inn_out/${core}_final.enc.dat $top
report_power -outfile inn_out/power_vectorless.rpt
say "VECTORLESS [grab_rpt inn_out/power_vectorless.rpt]"
set t0 [clock seconds]
source $::env(ACT_TCL)
say "ACTIVITY applied to $::sa_ok nets, failed on $::sa_bad nets ([expr {[clock seconds]-$t0}] s); first failures: $::sa_badlist"
report_power -outfile inn_out/power_activity2.rpt
catch {report_power -hierarchy all -outfile inn_out/power_activity2_hier.rpt}
catch {report_power -net -nworst 30 -outfile inn_out/power_activity2_nets.rpt}
say "ACTIVITY [grab_rpt inn_out/power_activity2.rpt]"
close $out
exit
