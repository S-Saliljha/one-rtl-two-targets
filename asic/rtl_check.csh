# RTL simulation in Xcelium (4-state, models latches with gated clocks, which Verilator cannot) of
# CoreMark and the 16 Embench programs for each variant given. Used for the latch register files.
#   csh asic/rtl_check.csh <variant> ...      ->  $RUNS/rtl_check/summary.txt (exit code, cycles, CRC)
# Needs the bundles in $BUNDLES (tools/mkbundle.py <variant> asic $BUNDLES/<variant>), and
# build/sw/coremark_it2/coremark.hex and build/sw/embench/*.hex.
set here = `dirname $0`
set here = `cd $here && pwd`
set root = `cd $here/.. && pwd`
source $here/env.csh
set nonomatch
set out = $RUNS/rtl_check
mkdir -p $out
cd $out
foreach core ($argv)
  set rtl = $BUNDLES/$core/rtl
  set base = `echo $core | cut -d_ -f1`
  rm -f flist_$core.f
  foreach f (`cat $BUNDLES/$core/files.txt`)
    echo "$rtl/$f" >> flist_$core.f
  end
  xrun -sv -64bit -timescale 1ns/1ps -define SYNTHESIS +incdir+$rtl -f flist_$core.f \
       $root/sim/tb/tb_$base.sv -top tb -elaborate -xmlibdirname xcd_$core -l comp_$core.log >& /dev/null
  if (`grep -c "\*E," comp_$core.log` != 0) then
    echo "$core COMPILE_FAILED" >> summary.txt
    continue
  endif
  foreach hex ($root/build/sw/coremark_it2/coremark.hex $root/build/sw/embench/*.hex)
    set b = `basename $hex .hex`
    xrun -R -xmlibdirname xcd_$core +hex=$hex -l run_${core}_$b.log >& /dev/null
    set ex = `grep "exit code" run_${core}_$b.log | sed 's/.*exit code \([0-9]*\) at cycle \([0-9]*\).*/\1 \2/'`
    set crc = `grep -c "crcstate      : 0x8e3a" run_${core}_$b.log`
    echo "$core $b exit_and_cycle $ex crc $crc" >> summary.txt
  end
end
cat summary.txt
