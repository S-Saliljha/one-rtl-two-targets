# Implementation-variability sweep for the FPGA clock-rate results.
# Each design is synthesised once per target period, then placed and routed with five
# placer directives. The spread of 1/(T - WNS) across these runs shows how much of a
# reported Fmax is tool noise rather than design.
#
# From the repository root, in the Vivado Tcl shell:  source fpga/fpga_sweep.tcl
# Set sweep_designs before sourcing to sweep other variants (pairs of variant and near-limit period).
# Results: build/fpga_out/fpga_sweep.csv (one line per run). Safe to re-run: finished runs are skipped.
source [file join [file dirname [info script]] impl.tcl]

# near-limit period from the earlier runs, then 25 percent tighter
set designs {
    pico        5.1
    hazard3     10.1
    cv32e40p    13.8
    ibex        14.4
    ibex_fpgarf 13.4
    scr1        18.7
    scr1_lutrf  14.9
}
if {[info exists sweep_designs]} { set designs $sweep_designs }
set directives {Default Explore ExtraTimingOpt ExtraNetDelay_high AltSpreadLogic_high}

set csv [file join $outroot fpga_sweep.csv]
file mkdir $outroot
set done {}
if {[file exists $csv]} {
    set fh [open $csv r]
    foreach l [lrange [split [read $fh] "\n"] 1 end] {
        set f [split $l ,]
        if {[llength $f] > 3} { lappend done "[lindex $f 0]:[lindex $f 1]:[lindex $f 2]" }
    }
    close $fh
} else {
    set fh [open $csv w]
    puts $fh "core,target_ns,place_directive,wns_ns,fmax_mhz,luts,ffs,runtime_s"
    close $fh
}

proc sweep_synth {core period dcp} {
    global kit outroot part clkport
    set rtl [file join $kit build fpga $core rtl]
    set fh [open [file join $kit build fpga $core top.txt] r]; set top [string trim [read $fh]]; close $fh
    set fh [open [file join $kit build fpga $core files.txt] r]; set files {}
    foreach l [split [read $fh] "\n"] { set l [string trim $l]; if {$l ne ""} { lappend files [file join $rtl $l] } }
    close $fh
    close_project -quiet
    create_project -in_memory -part $part
    read_verilog -sv $files
    set cp $clkport([lindex [split $core _] 0])
    set d [expr {0.3 * $period}]
    set xdc [file join [file dirname $dcp] constraints.xdc]
    set fh [open $xdc w]
    puts $fh "create_clock -name clk -period $period \[get_ports $cp\]"
    puts $fh "set_input_delay $d -clock clk \[get_ports -filter {DIRECTION == IN && NAME != $cp}\]"
    puts $fh "set_output_delay $d -clock clk \[get_ports -filter {DIRECTION == OUT}\]"
    close $fh
    read_xdc -mode out_of_context $xdc
    synth_design -top $top -part $part -mode out_of_context -flatten_hierarchy rebuilt \
        -include_dirs [list $rtl] -verilog_define SYNTHESIS
    write_checkpoint -force $dcp
    close_project
}

foreach {core tnear} $designs {
    foreach period [list $tnear [format %.1f [expr {0.75 * $tnear}]]] {
        set dir [file join $outroot sweep ${core}_$period]
        file mkdir $dir
        set dcp [file join $dir synth.dcp]
        foreach dirv $directives {
            if {[lsearch -exact $done "$core:$period:$dirv"] >= 0} { continue }
            if {[catch {
                if {![file exists $dcp]} { sweep_synth $core $period $dcp }
                set t0 [clock seconds]
                open_checkpoint $dcp
                opt_design
                place_design -directive $dirv
                phys_opt_design
                route_design
                set wns [get_property SLACK [lindex [get_timing_paths -setup -max_paths 1 -nworst 1] 0]]
                set u [report_utilization -return_string]
                set lut [grab $u {\|\s*Slice LUTs\*?\s*\|\s*(\d+)}]
                set ff  [grab $u {\|\s*Slice Registers\s*\|\s*(\d+)}]
                set fmax [format %.1f [expr {1000.0 / ($period - $wns)}]]
                set secs [expr {[clock seconds] - $t0}]
                set fh [open $csv a]
                puts $fh "$core,$period,$dirv,$wns,$fmax,$lut,$ff,$secs"
                close $fh
                puts "=== SWEEP $core $period $dirv: WNS $wns ns, Fmax $fmax MHz ($secs s)"
                close_design
            } err]} {
                puts "=== SWEEP FAILED $core $period $dirv : $err"
                set fh [open [file join $outroot failures.txt] a]; puts $fh "sweep $core $period $dirv : $err"; close $fh
                catch {close_design}; catch {close_project}
            }
        }
    }
}
puts "=== SWEEP DONE. Results: out/fpga_sweep.csv"
