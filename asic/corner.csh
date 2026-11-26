# Re-time routed designs with the slow library:  csh asic/corner.csh <period_ns> <variant> ...
set here = `dirname $0`
set here = `cd $here && pwd`
source $here/env.csh
set per = $1
shift
foreach c ($argv)
  cd $RUNS/${c}_${per}/innovus
  setenv CORE $c
  innovus -nowin -overwrite -files $here/corner.tcl -log corner >& /dev/null
  echo "[$c]"; cat corner_summary.txt
end
