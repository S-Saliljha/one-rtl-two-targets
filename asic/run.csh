# Synthesis (and optionally place-and-route) of one variant at one clock period.
#   csh asic/run.csh <variant> <period_ns> [pnr]        results in $RUNS/<variant>_<period>/
# Retries when the licence server refuses a checkout.
if ($#argv < 2) then
  echo "usage: csh asic/run.csh <variant> <period_ns> [pnr]"
  exit 1
endif
set here = `dirname $0`
set here = `cd $here && pwd`
source $here/env.csh
set core = $1
set per  = $2
set opt  = ""
if ($#argv >= 3) set opt = $3
set run  = $RUNS/${core}_${per}
mkdir -p $run/genus
cd $run/genus
setenv CORE $core
setenv PERIOD $per
set try = 0
while ($try < 6)
  rm -f stages.txt
  genus -f $here/genus.tcl -no_gui -log genus >& /dev/null
  if (-e stages.txt) break
  @ try++
  echo "[$core $per] genus licence refused, retry $try"
  sleep 90
end
echo "[$core $per] genus: failed stages = `grep -c STAGE_FAILED stages.txt`"
if ("$opt" == "pnr") then
  mkdir -p $run/innovus
  cd $run/innovus
  setenv GENUS_DIR $run/genus
  set try = 0
  while ($try < 6)
    rm -f stages.txt
    innovus -nowin -overwrite -files $here/innovus.tcl -log innovus >& /dev/null
    if (-e stages.txt) break
    @ try++
    echo "[$core $per] innovus licence refused, retry $try"
    sleep 90
  end
  echo "[$core $per] innovus: failed stages = `grep -c STAGE_FAILED stages.txt`"
endif
