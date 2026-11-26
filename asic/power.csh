# Activity-based power of a routed design (run with pnr at the given period first):
#   1. zero-delay gate-level simulation of the routed netlist in Xcelium, running <program.hex>
#   2. switching activity recorded between the program's start and stop cycle-counter reads (SAIF)
#   3. SAIF converted to per-net activity commands (Innovus 20.14 annotated this SAIF with zero toggles
#      when read directly) and power reported on the restored design
#   csh asic/power.csh <variant> <period_ns> <program.hex>
set here = `dirname $0`
set here = `cd $here && pwd`
set root = `cd $here/.. && pwd`
source $here/env.csh
set core = $1
set per  = $2
set hex  = $3
set base = `echo $core | cut -d_ -f1`
set run  = $RUNS/${core}_${per}
set half = `python3 -c "print($per/2)"`
mkdir -p $run/gl
cd $run/gl
rm -f act.saif act.tcf act_format.txt
set src  = "$CELL_V $run/innovus/inn_out/${core}_final.v $root/sim/tb/tb_${base}.sv"
set opts = "-sv -64bit -access +rwc -timescale 1ns/1ps -nospecify -notimingchecks -define GLSIM -define HALFP=$half -top tb +incdir+$BUNDLES/$core/rtl +hex=$hex"
xrun $opts -xminitialize 0 -input $here/gl_xrun.tcl $src -l xrun.log >& /dev/null
if (`grep -c TIMED_STOP xrun.log` == 0) then
  xrun $opts -input $here/gl_xrun.tcl $src -l xrun.log >& /dev/null
endif
echo "[$core] gate-level: `grep -c 'Correct operation validated' xrun.log` validated run(s), activity format `cat act_format.txt`"
python3 $root/tools/saif_rescale.py act.saif act_ns.saif
python3 $root/tools/saif2tcl.py act_ns.saif tb/dut $per act.tcl
cd $run/innovus
setenv CORE $core
setenv ACT_TCL $run/gl/act.tcl
innovus -nowin -overwrite -files $here/power.tcl -log power >& /dev/null
cat power2_summary.txt
