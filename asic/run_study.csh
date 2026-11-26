# All Cadence runs used in the paper (gsclib045, typical corner). Run from the repository root with
#   nohup csh asic/run_study.csh >& study.log &          (several days of tool time in total)
# Needs asic/env.csh, the bundles in $BUNDLES and build/sw/coremark_it2/coremark.hex.
set here = `dirname $0`
set here = `cd $here && pwd`
set root = `cd $here/.. && pwd`
source $here/env.csh
set hex = $root/build/sw/coremark_it2/coremark.hex

# 1. synthesis sweep (Genus only) and 400 MHz place-and-route of the five baseline cores (Table II)
csh $here/batch.csh syn pico:2.0 ibex:2.0 hazard3:2.0 cv32e40p:2.0 scr1:3.0 pico:1.5 ibex:1.5 hazard3:1.5 cv32e40p:1.5 scr1:1.5
csh $here/batch.csh pnr400 pico:2.5:pnr ibex:2.5:pnr hazard3:2.5:pnr cv32e40p:2.5:pnr scr1:2.5:pnr
# 2. near-limit place-and-route (post-route clock rate)
csh $here/batch.csh pnrmax pico:1.6:pnr hazard3:1.6:pnr cv32e40p:1.8:pnr ibex:1.8:pnr scr1:2.1:pnr
# 3. register-file variants at 400 MHz (Tables III and IV)
csh $here/batch.csh rf ibex_latch:2.5:pnr scr1_auto:2.5:pnr cv32e40p_lvt:2.5:pnr cve2:2.5:pnr cve2_auto:2.5:pnr \
                       cve2_latch:2.5:pnr cv32e40p_latch:2.5:pnr
# 4. prefetch-depth variants (Section IV-A)
csh $here/batch.csh pf ibex_nr4:2.5:pnr cv32e40p_fd4:2.5:pnr cv32e40p_fd8:2.5:pnr scr1_q4:2.5:pnr
# 5. activity-based power of every 400 MHz layout (gate-level CoreMark, 2 iterations)
foreach v (pico ibex hazard3 cv32e40p scr1 ibex_latch scr1_auto cv32e40p_lvt cve2 cve2_auto cve2_latch cv32e40p_latch \
           ibex_nr4 cv32e40p_fd4 cv32e40p_fd8 scr1_q4)
  csh $here/power.csh $v 2.5 $hex
end
# 6. slow-corner re-timing of the 400 MHz layouts, and the Xcelium RTL check of the latch register files
csh $here/corner.csh 2.5 pico ibex hazard3 cv32e40p scr1 ibex_latch
csh $here/rtl_check.csh ibex ibex_latch cve2 cve2_latch cv32e40p cv32e40p_latch
