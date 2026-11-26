# All Vivado runs used in the paper (Zynq-7020, xc7z020clg484-1). From the repository root, in the
# Vivado Tcl shell:   source fpga/run_study.tcl
# Expects build/fpga/<variant> bundles (python3 tools/mkbundle.py <variant> fpga build/fpga/<variant>)
# and build/sw/coremark_it1/coremark.hex. About 15 hours in total; each section can be run on its own
# by sourcing impl.tcl and calling fpga_core / fpga_power directly.
source [file join [file dirname [info script]] impl.tcl]
source [file join [file dirname [info script]] power.tcl]
file mkdir $outroot
proc try {args} {
    global outroot
    if {[catch {uplevel #0 $args} err]} {
        puts "=== FAILED $args : $err"
        set fh [open [file join $outroot failures.txt] a]; puts $fh "$args : $err"; close $fh
        catch {close_sim -force}; catch {close_project}; catch {close_design}
    }
}
set hex [file join $kit build sw coremark_it1 coremark.hex]

# 1. baseline cores and the authors' register-file options (Table II, Fig. 3)
set base {pico ibex hazard3 cv32e40p scr1 ibex_fpgarf scr1_lutrf}
foreach v $base { try fpga_core $v 20.0 }
foreach {v p} {pico 5.1 hazard3 10.1 cv32e40p 13.8 ibex 14.4 ibex_fpgarf 13.4 scr1 18.7 scr1_lutrf 14.9} { try fpga_core $v $p }
foreach v $base { try fpga_power $v 20.0 $hex }

# 2. tool rewrites (Table IV) and CVE2
set rw {scr1_auto cv32e40p_lvt cve2 cve2_auto}
foreach v $rw { try fpga_core $v 20.0 ; try fpga_power $v 20.0 $hex }

# 3. clock-gate mappings: BUFGCE and gated-clock conversion (Section III, rule R3)
foreach {v p} {ibex_cg 14.4 cv32e40p_cg 13.8 cve2_cg 14.4 ibex_gcc 14.4 cv32e40p_gcc 13.8 cve2_gcc 14.4} {
    try fpga_core $v 20.0 ; try fpga_core $v $p
}

# 4. latch register files on the FPGA (Table III)
foreach {v p} {ibex_latch 14.4 ibex_latch_gcc 14.4 cve2_latch 14.4 cve2_latch_gcc 14.4 cv32e40p_latch 13.8 cv32e40p_latch_gcc 13.8} {
    try fpga_core $v 20.0 ; try fpga_core $v $p
}

# 5. prefetch-depth variants (Section IV-A)
foreach {v p} {cv32e40p_fd4 13.8 cv32e40p_fd8 13.8 ibex_nr4 14.4 scr1_q4 18.7} { try fpga_core $v 20.0 ; try fpga_core $v $p }

# 6. stand-alone register files (Section IV-C)
foreach v {snitchrf_orig snitchrf_r1c snitchrf_authors cvxrf_orig cvxrf_r1c} { try fpga_core $v 4.0 }

# 7. implementation-variability sweep (five placer directives, two targets per design)
set sweep_designs {pico 5.1 hazard3 10.1 cv32e40p 13.8 ibex 14.4 ibex_fpgarf 13.4 scr1 18.7 scr1_lutrf 14.9
                   scr1_auto 18.7 cv32e40p_lvt 13.8 cve2 14.4 cve2_auto 14.4}
source [file join [file dirname [info script]] fpga_sweep.tcl]
puts "=== done: $outroot/fpga_results.csv, fpga_sweep.csv"
