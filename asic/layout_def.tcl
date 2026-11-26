# Writes the placement (DEF, no routing) of each routed 400 MHz layout; plot with tools/plot_layouts.py.
# Run from a shell that has sourced asic/env.csh:  innovus -nowin -files asic/layout_def.tcl
set cores {pico ibex hazard3 cv32e40p scr1 ibex_latch}
set out $::env(RUNS)/defs
file mkdir $out
set log [open $out/def_log.txt w]
foreach c $cores {
    cd $::env(RUNS)/${c}_2.5/innovus
    set fh [open $::env(BUNDLES)/$c/top.txt r]; set top [string trim [read $fh]]; close $fh
    if {[catch {restoreDesign inn_out/${c}_final.enc.dat $top} e]} { puts $log "$c restore failed: $e"; flush $log; continue }
    if {[catch {defOut $out/${c}.def} e]} { puts $log "$c defOut failed: $e" } else { puts $log "$c ok" }
    flush $log
    freeDesign
}
close $log
exit
