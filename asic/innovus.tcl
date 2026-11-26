# Innovus floorplan, place, CTS, route and sign-off checks for one core variant.
# Environment: CORE, GENUS_DIR (directory holding genus_out/), UTIL (default 0.5), LIB, LEF, QRC_TECH, STREAM_MAP, BUNDLES.
set sf [open stages.txt w]
proc note {msg} { global sf; puts $sf $msg; flush $sf; puts $msg }
proc stage {name script} {
    note "=== STAGE $name"
    if {[catch {uplevel #0 $script} err]} { note "STAGE_FAILED $name : $err"; return 0 }
    note "STAGE_DONE $name   (still check the log for **ERROR lines)"
    return 1
}
set core $::env(CORE)
set gdir $::env(GENUS_DIR)
set util 0.5
if {[info exists ::env(UTIL)]} { set util $::env(UTIL) }
file mkdir inn_out
set netlist $gdir/genus_out/${core}_netlist.v
set sdc     $gdir/genus_out/${core}_out.sdc
set lib     $::env(LIB)
set fh [open $::env(BUNDLES)/$core/top.txt r]; set topcell [string trim [read $fh]]; close $fh
foreach f [list $netlist $sdc $lib] { if {![file exists $f]} { note "ERROR: missing $f"; close $sf; exit 1 } }
note "CORE $core TOP $topcell UTIL $util"
# gsclib045: the "fixed" LEF carries default vias; layers Metal1..Metal9, site CoreSite, 2000 DBU
set lef_set [list $::env(LEF)]
set site CoreSite; set dbu 2000; set topH Metal9; set topV Metal8
set qrctech $::env(QRC_TECH)
set maps [list $::env(STREAM_MAP)]

set fp [open core_mmmc.tcl w]
puts $fp "create_library_set -name typ_lib -timing \[list $lib\]"
puts $fp "create_rc_corner -name typ_rc -qx_tech_file $qrctech -T 25"
puts $fp "create_delay_corner -name typ_dc -library_set typ_lib -rc_corner typ_rc"
puts $fp "create_constraint_mode -name func -sdc_files \[list $sdc\]"
puts $fp "create_analysis_view -name typ_view -constraint_mode func -delay_corner typ_dc"
puts $fp "set_analysis_view -setup {typ_view} -hold {typ_view}"
close $fp

# ---------- 3. load, floorplan, power
stage init {
    set init_lef_file $lef_set
    set init_verilog $netlist
    set init_top_cell $topcell
    set init_pwr_net VDD
    set init_gnd_net VSS
    set init_mmmc_file [file normalize core_mmmc.tcl]
    init_design
}
stage settings {
    setDesignMode -process 45
    setMultiCpuUsage -localCpu 4
}
stage floorplan {
    floorPlan -site $site -r 1.0 $util 10 10 10 10
}
stage power_connect {
    globalNetConnect VDD -type pgpin -pin VDD -inst * -verbose
    globalNetConnect VSS -type pgpin -pin VSS -inst * -verbose
}
stage power_rings {
    addRing -nets {VDD VSS} -type core_rings -follow core -layer [list top $topH bottom $topH left $topV right $topV] -width 1.0 -spacing 0.5 -offset 1.0
}
stage power_rails {
    sroute -connect {corePin} -nets {VDD VSS} -allowJogging 1 -allowLayerChange 1
}

# ---------- 4. place, clock tree, route
stage place {
    setPlaceMode -place_global_place_io_pins true
    placeDesign
}
stage opt_pre_cts {
    optDesign -preCTS
}
stage cts {
    create_ccopt_clock_tree_spec
    ccopt_design
}
stage opt_post_cts {
    optDesign -postCTS
}
stage route {
    routeDesign -globalDetail
}
stage opt_post_route {
    setAnalysisMode -analysisType onChipVariation -cppr both
    setExtractRCMode -engine postRoute
    optDesign -postRoute
}
stage fillers {
    addFiller -cell {FILL64 FILL32 FILL16 FILL8 FILL4 FILL2 FILL1}
}

# ---------- 5. reports and checks
stage report_timing {
    timeDesign -postRoute -outDir inn_out/timing
    timeDesign -postRoute -hold -outDir inn_out/timing
}
stage report_power {
    report_power -outfile inn_out/power.rpt
    catch {report_power -hierarchy all -outfile inn_out/power_hier.rpt}
}
stage report_area {
    summaryReport -noHtml -outfile inn_out/summary.rpt
}
stage check_drc {
    verify_drc -report inn_out/drc.rpt
}
stage check_connectivity {
    verifyConnectivity -type all -report inn_out/conn.rpt
}
stage unrouted_check {
    set fh [open inn_out/conn.rpt r]
    set txt [read $fh]
    close $fh
    set n [regexp -all {no routing} $txt]
    note "UNROUTED_NETS $n   (0 means every net is routed)"
}

# ---------- 6. save and write the layout file
stage save {
    saveDesign inn_out/${core}_final.enc
    defOut -floorplan -netlist -routing inn_out/${core}_final.def
    saveNetlist inn_out/${core}_final.v
}
stage gds {
    set mapfile ""
    if {[llength $maps]} { set mapfile [lindex $maps 0] }
    if {$mapfile ne ""} {
        # the kit's map file says M1.., the LEF says Metal1..
        set fh [open $mapfile r]; set txt [read $fh]; close $fh
        set nfix 0
        if {[string match -nocase Metal* $topH]} {
            set nfix [regsub -all {\mM([0-9]+)\M} $txt {Metal\1} txt]
        }
        set fh [open inn_out/streamOut_fixed.map w]; puts -nonewline $fh $txt; close $fh
        note "GDS MAP: $nfix layer names translated, written to inn_out/streamOut_fixed.map"
        set mapfile inn_out/streamOut_fixed.map
    }
    set cmd [list streamOut inn_out/${core}.gds -libName DesignLib -units $dbu]
    if {$mapfile ne ""} { lappend cmd -mapFile $mapfile }
    note "RUNNING: $cmd"
    eval $cmd
}

note "FINISHED"
close $sf
exit
