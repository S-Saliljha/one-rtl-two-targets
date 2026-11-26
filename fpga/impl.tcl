# Vivado non-project flow for one core variant: synthesis, place, route, reports (out-of-context).
#   fpga_core <variant> <period_ns>
# Sources come from build/fpga/<variant> (tools/mkbundle.py <variant> fpga build/fpga/<variant>).
# Results: build/fpga_out/<variant>_<period>/ and one line in build/fpga_out/fpga_results.csv
set kit [file normalize [file join [file dirname [info script]] ..]]
set outroot [file join $kit build fpga_out]
set part xc7z020clg484-1
array set clkport {pico clk ibex clk_i hazard3 clk cv32e40p clk_i scr1 clk cve2 clk_i snitchrf clk_i cvxrf clk}

proc grab {txt pat} {
    if {[regexp $pat $txt -> v]} { return $v }
    return ""
}

proc fpga_core {core period} {
    global kit outroot part clkport
    set out [file join $outroot ${core}_$period]
    file mkdir $out
    set rtl [file join $kit build fpga $core rtl]
    set fh [open [file join $kit build fpga $core top.txt] r]; set top [string trim [read $fh]]; close $fh
    set fh [open [file join $kit build fpga $core files.txt] r]; set files {}
    foreach l [split [read $fh] "\n"] { set l [string trim $l]; if {$l ne ""} { lappend files [file join $rtl $l] } }
    close $fh
    set t0 [clock seconds]
    puts "=== $core at $period ns: [llength $files] files, top $top"

    close_project -quiet
    create_project -in_memory -part $part
    read_verilog -sv $files

    # same constraint style as the ASIC flow: input/output delays of 30% of the period
    set cp $clkport([lindex [split $core _] 0])
    set d [expr {0.3 * $period}]
    set xdc [file join $out constraints.xdc]
    set fh [open $xdc w]
    puts $fh "create_clock -name clk -period $period \[get_ports $cp\]"
    puts $fh "set_input_delay $d -clock clk \[get_ports -filter {DIRECTION == IN && NAME != $cp}\]"
    puts $fh "set_output_delay $d -clock clk \[get_ports -filter {DIRECTION == OUT}\]"
    close $fh
    read_xdc -mode out_of_context $xdc

    # variants ending in _gcc keep the core's latch clock gate and ask Vivado to convert it to clock enables
    set gcc [expr {[string match *_gcc $core] ? "on" : "off"}]
    synth_design -top $top -part $part -mode out_of_context -flatten_hierarchy rebuilt \
        -include_dirs [list $rtl] -verilog_define SYNTHESIS -gated_clock_conversion $gcc
    report_clock_networks -file [file join $out clock_networks.rpt]
    report_utilization -file [file join $out util_synth.rpt]
    opt_design
    place_design
    phys_opt_design
    route_design

    report_utilization -file [file join $out util.rpt]
    report_utilization -hierarchical -file [file join $out util_hier.rpt]
    report_timing_summary -max_paths 5 -file [file join $out timing.rpt]
    report_power -file [file join $out power.rpt]
    write_checkpoint -force [file join $out routed.dcp]

    set u [report_utilization -return_string]
    set_units -power W
    set p [report_power -return_string]
    set wns [get_property SLACK [lindex [get_timing_paths -setup -max_paths 1 -nworst 1] 0]]
    set whs [get_property SLACK [lindex [get_timing_paths -hold  -max_paths 1 -nworst 1] 0]]
    set lut   [grab $u {\|\s*Slice LUTs\*?\s*\|\s*(\d+)}]
    set lutm  [grab $u {\|\s*LUT as Memory\s*\|\s*(\d+)}]
    set ff    [grab $u {\|\s*Slice Registers\s*\|\s*(\d+)}]
    set dsp   [grab $u {\|\s*DSPs\s*\|\s*(\d+)}]
    set bram  [grab $u {\|\s*Block RAM Tile\s*\|\s*([\d.]+)}]
    set ptot  [grab $p {\|\s*Total On-Chip Power \(W\)\s*\|\s*([\d.]+)}]
    set pdyn  [grab $p {\|\s*Dynamic \(W\)\s*\|\s*([\d.]+)}]
    set pstat [grab $p {\|\s*Device Static \(W\)\s*\|\s*([\d.]+)}]
    set fmax ""
    if {$wns ne ""} { set fmax [format %.1f [expr {1000.0 / ($period - $wns)}]] }
    set secs [expr {[clock seconds] - $t0}]
    set csv [file join $outroot fpga_results.csv]
    set new [expr {![file exists $csv]}]
    set fh [open $csv a]
    if {$new} { puts $fh "core,period_ns,wns_ns,whs_ns,fmax_mhz,luts,lut_as_mem,ffs,dsps,bram_tiles,power_total_w,power_dynamic_w,power_static_w,runtime_s" }
    puts $fh "$core,$period,$wns,$whs,$fmax,$lut,$lutm,$ff,$dsp,$bram,$ptot,$pdyn,$pstat,$secs"
    close $fh
    puts "=== RESULT $core $period: WNS $wns ns, Fmax $fmax MHz, LUT $lut, FF $ff, DSP $dsp, BRAM $bram, dynamic power $pdyn W ($secs s)"
    close_project
}
