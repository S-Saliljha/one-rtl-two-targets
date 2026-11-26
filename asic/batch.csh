# Run several variant:period[:pnr] jobs, three at a time (licence limit), e.g.
#   nohup csh asic/batch.csh b5 pico:2.5:pnr ibex:2.5:pnr hazard3:1.5 >& batch.log &
set here = `dirname $0`
set here = `cd $here && pwd`
source $here/env.csh
set name = $1
shift
set n = 0
foreach job ($argv)
  set core = `echo $job | cut -d: -f1`
  set per  = `echo $job | cut -d: -f2`
  set opt  = `echo $job | cut -d: -f3`
  csh $here/run.csh $core $per $opt >& $RUNS/${name}_${core}_${per}.progress &
  @ n++
  if ($n >= 3) then
    wait
    set n = 0
  endif
end
wait
cat $RUNS/${name}_*.progress
