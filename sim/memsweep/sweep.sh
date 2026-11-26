#!/bin/sh
# Re-run the memory-latency study of Section IV-A.
#   sim/memsweep/sweep.sh coremark   -> build/memsweep/coremark.csv  (jobs_coremark.txt, 225 runs)
#   sim/memsweep/sweep.sh embench    -> build/memsweep/embench.csv   (jobs_embench.txt, 336 runs)
# Needs build/sw/coremark_it10/coremark.hex and, for embench, build/sw/embench/<program>.hex
# (bench/coremark/build.sh, bench/embench/build.sh). Runs in parallel on all CPUs.
set -e
ROOT=$(cd "$(dirname "$0")/../.." && pwd); H=$ROOT/sim/memsweep; OUT=$ROOT/build/memsweep
mkdir -p "$OUT"
case $1 in
coremark)
    for v in $(cut -d' ' -f3 "$H/jobs_coremark.txt" | sort -u); do "$H/build.sh" "$v"; done
    hex=$ROOT/build/sw/coremark_it10/coremark.hex
    echo "core,variant,iL,iI,iQ,dL,dI,dQ,ticks,crc_ok,i_acc,i_stall,i_meanout,i_maxout,d_acc,d_stall,d_meanout,d_maxout" > "$OUT/coremark.csv"
    nproc_=$(nproc)
    while read -r core var v args; do
        echo "$core $var $v $args"
    done < "$H/jobs_coremark.txt" | xargs -P "$nproc_" -L 1 sh -c '
        out=$("'"$OUT"'/obj_$2/s" +hex="'"$hex"'" $3 $4 $5 $6 $7 $8 2>&1)
        ticks=$(echo "$out" | awk "/Total ticks/{print \$4}")
        ok=$(echo "$out" | grep -c "crclist       : 0xe714\|crcmatrix     : 0x1fd7\|crcstate      : 0x8e3a")
        st() { echo "$out" | grep "\[tb\] $1:" | sed "s/.*: //" | tr " " "\n" | awk -F= -v k=$2 "\$1==k{print \$2}"; }
        echo "$0,$1,$(st i L),$(st i I),$(st i Q),$(st d L),$(st d I),$(st d Q),$ticks,$ok,$(st i acc),$(st i stall),$(st i mean_out),$(st i max_out),$(st d acc),$(st d stall),$(st d mean_out),$(st d max_out)"
    ' >> "$OUT/coremark.csv"
    echo "wrote $OUT/coremark.csv" ;;
embench)
    for v in $(cut -d' ' -f5 "$H/jobs_embench.txt" | sort -u | grep -v '^pico$'); do "$H/build.sh" "$v"; done
    echo "core,mode,L,program,cycles,exit" > "$OUT/embench.csv"
    while read -r core mode L prog v args; do
        hex=$ROOT/build/sw/embench/$prog.hex
        if [ "$v" = pico ]; then out=$("$ROOT/sim/run.sh" pico "$hex" $args 2>&1)
        else out=$("$OUT/obj_$v/s" +hex="$hex" $args 2>&1); fi
        cyc=$(echo "$out" | sed -n 's/.*EMBENCH_CYCLES \([0-9]*\).*/\1/p' | head -1)
        ex=$(echo "$out" | sed -n 's/.*exit code \([0-9]*\).*/\1/p' | head -1)
        echo "$core,$mode,$L,$prog,$cyc,$ex"
    done < "$H/jobs_embench.txt" >> "$OUT/embench.csv"
    echo "wrote $OUT/embench.csv" ;;
*) echo "usage: sim/memsweep/sweep.sh coremark|embench"; exit 1 ;;
esac
