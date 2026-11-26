#!/bin/sh
# Build (once) and run a Verilator simulation of one core variant.
#   sim/run.sh <variant> <program.hex> [plusargs...]        e.g. sim/run.sh hazard3 build/sw/coremark.hex +ws=1
# Set TB=pipelined to use the pipelined-memory testbenches (ibex, cv32e40p, scr1 variants only).
# Note: Ibex's latch register file refuses to run under Verilator (use a 4-state simulator).
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
v=$1; hex=$2; shift 2
base=${v%%_*}
tbdir=tb; [ "${TB:-}" = pipelined ] && tbdir=tb_pipelined
b=$ROOT/build/asic/$v
[ -f "$b/files.txt" ] || python3 "$ROOT/tools/mkbundle.py" "$v" asic "$b" >/dev/null
obj=$ROOT/build/sim/${v}_$tbdir
if [ ! -x "$obj/sim" ]; then
    mkdir -p "$ROOT/build/sim"
    { echo "+incdir+$b/rtl"; sed "s|^|$b/rtl/|" "$b/files.txt"; } > "$obj.f"
    verilator --binary --timing -O3 -Wno-fatal -Wno-lint -Wno-style -Wno-BLKANDNBLK \
        --top-module tb -Mdir "$obj" -f "$obj.f" "$ROOT/sim/$tbdir/tb_$base.sv" -o sim > "$obj.build.log" 2>&1 \
        || { tail -20 "$obj.build.log"; exit 1; }
fi
exec "$obj/sim" +hex="$hex" "$@"
