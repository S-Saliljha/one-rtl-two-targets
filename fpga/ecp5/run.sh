#!/bin/sh
# Open-source ECP5 check of the rewrites (Table IV, lower block): Yosys + nextpnr on a Lattice LFE5U-85F.
#   fpga/ecp5/run.sh [seeds] [variant ...]     default: 3 seeds, the six designs of the paper
# Uses the FPGA bundles (pass-through clock gates; latch clock gates form combinational loops on ECP5).
# Results: build/ecp5/<variant>/ and one summary line per design.  Needs: sv2v, yosys, nextpnr-ecp5.
set -e
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
seeds=${1:-3}; [ $# -gt 0 ] && shift
designs=${*:-"scr1 scr1_auto cv32e40p cv32e40p_lvt cve2 cve2_auto"}
mkdir -p "$ROOT/build/ecp5"
for v in $designs; do
    b=$ROOT/build/fpga/$v
    [ -f "$b/files.txt" ] || python3 "$ROOT/tools/mkbundle.py" "$v" fpga "$b" > /dev/null
    python3 "$ROOT/tools/rtt/flist.py" bundle "$b" "$ROOT/build/ecp5/$v.f"
    (cd "$ROOT/build/ecp5" && "$ROOT/fpga/ecp5/flow.sh" "$v" "$(cat "$b/top.txt")" "$ROOT/build/ecp5/$v.f" "$seeds")
done
