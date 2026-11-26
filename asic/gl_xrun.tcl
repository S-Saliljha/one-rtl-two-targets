# Xcelium control: run to the start of the timed region, record switching activity until its end.
# Writes act.saif (or act.tcf if SAIF dumping is not available).

set fmt none
run
if {![catch {dumpsaif -scope tb.dut -hierarchy -internal -output act.saif -overwrite} e]} {
    set fmt saif
} elseif {![catch {dumpsaif -scope tb.dut -output act.saif -overwrite} e2]} {
    set fmt saif
} elseif {![catch {dumptcf -scope tb.dut -output act.tcf -overwrite} e3]} {
    set fmt tcf
} else {
    puts "ACTIVITY_DUMP_FAILED: $e | $e2 | $e3"
}
puts "ACTIVITY_FORMAT $fmt"
set fh [open act_format.txt w]; puts $fh $fmt; close $fh
run
if {$fmt eq "saif"} { dumpsaif -end }
if {$fmt eq "tcf"}  { dumptcf -end }
run
exit
