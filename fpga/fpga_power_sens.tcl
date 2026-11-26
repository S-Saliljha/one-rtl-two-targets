# Sensitivity of the FPGA power estimate to the nets that the routed-netlist SAIF did not cover.
# For each design: open routed.dcp, read the existing activity_net.saif, then re-run report_power
# with the default toggle rate for unannotated nets set to 0, 6.25, 12.5 (Vivado default), 25 and 50 percent.
# Power is reported in mW so values are not rounded to whole milliwatts.
#
# From the repository root, in the Vivado Tcl shell:  source fpga/fpga_power_sens.tcl
# Output: build/fpga_out/fpga_power_sens.csv (needs the 20 ns runs and their activity_net.saif)
set kit [file normalize [file join [file dirname [info script]] ..]]
set outroot [file join $kit build fpga_out]
set designs {pico hazard3 cv32e40p ibex ibex_fpgarf scr1 scr1_lutrf}
set rates {0 6.25 12.5 25 50}
set csv [file join $outroot fpga_power_sens.csv]
set fh [open $csv w]
puts $fh "core,default_toggle_pct,dynamic_mw,clocks_mw,signals_mw,logic_mw,dsp_mw,bram_mw,static_mw,confidence,saif_nets_matched"
close $fh

proc grabv {txt pat} { if {[regexp $pat $txt -> v]} { return $v } { return "" } }

foreach c $designs {
    set dir [file join $outroot ${c}_20.0]
    set dcp [file join $dir routed.dcp]
    set saif [file join $dir activity_net.saif]
    if {![file exists $dcp] || ![file exists $saif]} { puts "=== SENS skip $c (missing files)"; continue }
    if {[catch {
        open_checkpoint $dcp
        set_units -power mW
        read_saif -strip_path tb/dut $saif
        foreach t $rates {
            set_switching_activity -default_toggle_rate $t
            set p [report_power -return_string]
            set fr [open [file join $dir power_sens_$t.rpt] w]; puts $fr $p; close $fr
            set dyn  [grabv $p {Dynamic \(mW\)\s*\|\s*([0-9.]+)}]
            set stat [grabv $p {Device Static \(mW\)\s*\|\s*([0-9.]+)}]
            set clk  [grabv $p {\|\s*Clocks\s*\|\s*([0-9.<]+)}]
            set sig  [grabv $p {\|\s*Signals\s*\|\s*([0-9.<]+)}]
            set lg   [grabv $p {\|\s*Slice Logic\s*\|\s*([0-9.<]+)}]
            set dsp  [grabv $p {\|\s*DSPs\s*\|\s*([0-9.<]+)}]
            set bram [grabv $p {\|\s*Block RAM\s*\|\s*([0-9.<]+)}]
            set conf [grabv $p {Confidence Level\s*\|\s*(\w+)}]
            set matched [grabv $p {Design Nets Matched\s*\|\s*([0-9.]+%)}]
            set fh [open $csv a]
            puts $fh "$c,$t,$dyn,$clk,$sig,$lg,$dsp,$bram,$stat,$conf,$matched"
            close $fh
            puts "=== SENS $c toggle $t%: dynamic $dyn mW ($conf)"
        }
        set_units -power W
        close_design
    } err]} {
        puts "=== SENS FAILED $c : $err"
        catch {close_design}
    }
}
puts "=== SENS DONE. Results: out/fpga_power_sens.csv"
