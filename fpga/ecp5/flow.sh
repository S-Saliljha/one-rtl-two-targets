#!/bin/bash
# flow.sh <name> <top> <filelist (+incdir lines allowed)> [seeds] -> results in <name>/ ; ECP5 LFE5U-85F, open-source flow
set -u
n=$1; top=$2; fl=$3; seeds=${4:-1}
mkdir -p $n; cd $n
inc=$(grep '^+incdir+' $fl | sed 's/^+incdir+/-I /' | tr '\n' ' ')
src=$(grep -v '^+incdir+' $fl | grep -v '\.svh$' | tr '\n' ' ')
sv2v $inc -DSYNTHESIS --top=$top $src > design.v 2> sv2v.log || { echo "$n: sv2v failed"; tail -5 sv2v.log; exit 1; }
yosys -q -l yosys.log -p "read_verilog design.v; synth_ecp5 -top $top -json design.json; tee -o stat.txt stat" > /dev/null 2>&1 || { echo "$n: yosys failed"; grep -i error yosys.log | head -3; exit 1; }
fmax=""
for s in $(seq 1 $seeds); do
  nextpnr-ecp5 --85k --package CABGA381 --json design.json --freq 200 --out-of-context --seed $s --timing-allow-fail -l pnr_$s.log > /dev/null 2>&1 || { echo "$n: nextpnr failed seed $s"; tail -3 pnr_$s.log; continue; }
  fmax="$fmax $(grep -o "Max frequency for clock[^:]*: [0-9.]* MHz" pnr_$s.log | tail -1 | grep -o "[0-9.]*  *MHz" | awk '{print $1}')"
done
luts=$(grep -E "^\s+LUT4\s" stat.txt | head -1 | awk '{print $2}')
ff=$(grep -E "TRELLIS_FF" stat.txt | head -1 | awk '{print $2}')
ram=$(grep -E "TRELLIS_DPR16X4|DP16KD" stat.txt | awk '{printf "%s=%s ", $1, $2}')
echo "$n fmax=[$fmax ] lut4=$luts ff=$ff $ram"
