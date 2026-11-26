#!/bin/sh
# Regenerate every register file rewritten by the tool, from the pinned upstream sources.
# Output: build/rewrites/<variant>/<file>, used by tools/mkbundle.py for the *_auto, *_lvt,
# *_latch and *_r1c variants.  Needs: third_party/fetch.sh all, Python with pyslang.
set -e
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
T=$ROOT/tools/rtt; B=$ROOT/build; RW=$B/rewrites; TP=$ROOT/third_party
mkdir -p "$B/flists" "$RW"
bundle() { [ -f "$B/asic/$1/files.txt" ] || python3 "$ROOT/tools/mkbundle.py" "$1" asic "$B/asic/$1" > /dev/null; }

# R1a: SCR1 packed register array with reset -> unpacked array, no reset
bundle scr1
python3 "$T/flist.py" bundle "$B/asic/scr1" "$B/flists/scr1.f"
python3 "$T/rtfix_r1a.py" "$B/flists/scr1.f" scr1_syn_top scr1_syn_top.core.i_pipe_top.i_pipe_mprf.mprf_int "$RW/scr1_auto"

# R1b: CV32E40P two-write-port register file -> two LUT-RAM banks + live-value table
mkdir -p "$RW/cv32e40p_lvt"
python3 "$T/rtfix_cv_lvt.py" "$TP/cv32e40p/rtl/cv32e40p_register_file_ff.sv" "$RW/cv32e40p_lvt/cv32e40p_register_file_ff.sv"

# R1c (template form): CVE2 per-entry flip-flops -> one array
mkdir -p "$RW/cve2_auto" "$RW/cve2_latch"
python3 "$T/rtfix_rf1w.py" "$TP/cve2/rtl/cve2_register_file_ff.sv" "$RW/cve2_auto/cve2_register_file_ff.sv"

# latch rule (ASIC): CVE2 flip-flop register file -> latch words with per-word clock gates
python3 "$T/rtfix_rf_latch.py" "$TP/cve2/rtl/cve2_register_file_ff.sv" "$RW/cve2_latch/cve2_register_file_ff.sv" \
    cve2_clock_gate scan_cg_en_i

# R1c (general form): Snitch and CV32E40X register files, found and rewritten in the full cores
python3 "$T/flist.py" template "$T/corpus/snitch.f" "$B/flists/snitch.f"
python3 "$T/rtfix_r1c.py" "$B/flists/snitch.f" snitch snitch.i_snitch_regfile.mem "$RW/snitchrf_r1c"
python3 "$T/flist.py" template "$T/corpus/cv32e40x.f" "$B/flists/cv32e40x.f"
python3 "$T/rtfix_r1c.py" "$B/flists/cv32e40x.f" cv32e40x_core \
    cv32e40x_core.register_file_wrapper_i.register_file_i.mem "$RW/cvxrf_r1c"

# preconditions that must refuse
python3 "$T/flist.py" template "$T/corpus/cv32e40s.f" "$B/flists/cv32e40s.f"
if python3 "$T/rtfix_r1c.py" "$B/flists/cv32e40s.f" cv32e40s_core \
       cv32e40s_core.register_file_wrapper_i.register_file_i.mem "$RW/refused_cv32e40s" 2> "$RW/refusals.txt"; then
    echo "ERROR: CV32E40S was rewritten; expected a refusal"; exit 1
fi
if python3 "$T/rtfix_r1a.py" "$B/flists/snitch.f" snitch snitch.i_snitch_regfile.mem "$RW/refused_snitch_r1a" 2>> "$RW/refusals.txt"; then
    echo "ERROR: R1a accepted Snitch; expected a refusal"; exit 1
fi
echo "refusals (expected):"; sed 's/^/  /' "$RW/refusals.txt"

# the Snitch R1a rewrite discussed in Section IV-E (equivalent, but no LUT RAM): precondition skipped
python3 "$T/rtfix_r1a.py" "$B/flists/snitch.f" snitch snitch.i_snitch_regfile.mem "$RW/snitch_r1a_forced" --no-address-check

echo "rewrites in $RW:"; ls -1 "$RW"
