# Re-time a restored routed design with the slow library (nothing is re-implemented).
# Environment: CORE, SLOW_LIB, BUNDLES. Run inside the run's innovus/ directory.
set core $::env(CORE)
set slow $::env(SLOW_LIB)
set out [open corner_summary.txt w]
proc say {m} { global out; puts $out $m; flush $out; puts $m }
proc wns {f} {
    if {[catch {set fh [open "|gzip -dc $f" r]; set t [read $fh]; close $fh}]} { return "?" }
    if {[regexp {WNS \(ns\):\|\s*(-?[\d.]+)} $t -> v]} { return $v }
    return "?"
}
set fh [open $::env(BUNDLES)/$core/top.txt r]; set top [string trim [read $fh]]; close $fh
restoreDesign inn_out/${core}_final.enc.dat $top
say "LIB $slow"
set ok 0
if {![catch {update_library_set -name typ_lib -timing [list $slow]} e]} { set ok 1; say "update_library_set ok" } else { say "update_library_set failed: $e" }
if {$ok} {
    setAnalysisMode -analysisType onChipVariation -cppr both
    catch {setExtractRCMode -engine postRoute}
    timeDesign -postRoute -outDir inn_out/timing_slow -prefix slow
    timeDesign -postRoute -hold -outDir inn_out/timing_slow -prefix slow
    say "SLOW setup WNS [wns inn_out/timing_slow/slow.summary.gz] ns ; hold WNS [wns inn_out/timing_slow/slow_hold.summary.gz] ns"
    catch {report_timing -max_paths 1 > inn_out/timing_slow/slow_worst_path.rpt}
}
close $out
exit
