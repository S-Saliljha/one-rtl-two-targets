#!/bin/sh
# Build the memory-model simulation of one variant:  sim/memsweep/build.sh <variant>
# ibex, cv32e40p, scr1, cve2 (and their variants) use memport.sv: latency +L, interval +I,
# outstanding requests +Q, per port (+iL/+iI/+iQ, +dL/+dI/+dQ). hazard3 uses tbh_hazard3.sv (same
# plusargs, AHB-Lite). pico has no pipelined bus: its blocking runs use sim/run.sh with +ws.
set -e
ROOT=$(cd "$(dirname "$0")/../.." && pwd); H=$ROOT/sim/memsweep
v=$1; base=${v%%_*}
b=$ROOT/build/asic/$v; obj=$ROOT/build/memsweep/obj_$v
[ -f "$b/files.txt" ] || python3 "$ROOT/tools/mkbundle.py" "$v" asic "$b" > /dev/null
[ -x "$obj/s" ] && exit 0
mkdir -p "$ROOT/build/memsweep"
{ echo "+incdir+$b/rtl"; sed "s|^|$b/rtl/|" "$b/files.txt"; } > "$obj.f"
if [ "$base" = hazard3 ]; then tb="$H/tbh_hazard3.sv"; else tb="$H/memport.sv $H/tbm_$base.sv"; fi
verilator --binary --timing -O3 -Wno-fatal -Wno-lint -Wno-style -Wno-BLKANDNBLK --top-module tb \
    -Mdir "$obj" -f "$obj.f" $tb -o s > "$obj.log" 2>&1 || { tail -20 "$obj.log"; exit 1; }
echo "built $v"
