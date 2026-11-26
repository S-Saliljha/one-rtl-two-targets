# Save a picture of each routed 400 MHz layout at the same scale (needs the GUI: innovus -win -files ...).
set cores {pico ibex hazard3 cv32e40p scr1 ibex_latch}
file mkdir $::env(RUNS)/pics
set log [open $::env(RUNS)/pics/pics_log.txt w]
foreach c $cores {
    set d $::env(RUNS)/${c}_2.5/innovus
    cd $d
    set fh [open $::env(BUNDLES)/$c/top.txt r]; set top [string trim [read $fh]]; close $fh
    if {[catch {restoreDesign inn_out/${c}_final.enc.dat $top} e]} { puts $log "$c restore failed: $e"; continue }
    set box [dbGet top.fPlan.box]
    puts $log "$c die box (um): $box"
    catch {setLayerPreference allM1Cont -isVisible 1}
    catch {zoomBox -5 -5 340 340}
    set f $::env(RUNS)/pics/${c}_layout
    if {[catch {dumpToGIF $f.gif} e]} {
        puts $log "$c dumpToGIF failed: $e"
        catch {gui_dump_picture $f.png -format png} e2
        puts $log "$c gui_dump_picture: $e2"
    }
    flush $log
    freeDesign
}
close $log
exit
