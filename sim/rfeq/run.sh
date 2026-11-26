#!/bin/sh
# Random differential tests (Ibex flip-flop vs FPGA register file, SCR1 original vs LUT-RAM version,
# CV32E40P original vs the R1b rewrite) of the register-file rewrites (10 million cycles each, every read port
# compared every cycle), run before the formal proofs existed and kept as a second check.
#   sim/rfeq/run.sh          needs Verilator, sv2v and tools/rtt/run_rewrites.sh
set -e
ROOT=$(cd "$(dirname "$0")/../.." && pwd); H=$ROOT/sim/rfeq; W=$ROOT/build/rfeq
mkdir -p "$W"
for v in ibex scr1 scr1_lutrf cv32e40p; do
    [ -f "$ROOT/build/asic/$v/files.txt" ] || python3 "$ROOT/tools/mkbundle.py" "$v" asic "$ROOT/build/asic/$v" > /dev/null
done
I=$ROOT/build/asic/ibex/rtl; S=$ROOT/build/asic/scr1/rtl; L=$ROOT/build/asic/scr1_lutrf/rtl
# renamed copies so that the original and the variant can live in one simulation
# (each SCR1 file is converted with its own configuration header: the LUT-RAM version has no MPRF reset)
sv2v -I"$S" "$S/scr1_arch_types.svh" "$S/scr1_pipe_mprf.sv" | sed 's/scr1_pipe_mprf\b/mprf_orig/g' > "$W/mprf_orig.sv"
sv2v -I"$L" "$L/scr1_arch_types.svh" "$L/scr1_pipe_mprf.sv" | sed 's/scr1_pipe_mprf\b/mprf_lutrf/g' > "$W/mprf_lutrf.sv"
verilator --binary --timing -O3 -Wno-fatal -Wno-lint -Wno-style --top-module tb_rfeq -Mdir "$W/obj_rfeq" -I"$I" -I"$S" \
    "$I/prim_assert.sv" "$I/ibex_pkg.sv" "$I/ibex_register_file_ff.sv" "$I/ibex_register_file_fpga.sv" \
    "$W/mprf_orig.sv" "$W/mprf_lutrf.sv" "$H/tb_rfeq.sv" -o s > "$W/rfeq.log" 2>&1 \
    || { tail -20 "$W/rfeq.log"; exit 1; }
"$W/obj_rfeq/s"
C=$ROOT/third_party/cv32e40p/rtl/cv32e40p_register_file_ff.sv
sed 's/cv32e40p_register_file\b/rf_orig/g' "$C" > "$W/rf_orig.sv"
sed 's/cv32e40p_register_file\b/rf_new/g' "$ROOT/build/rewrites/cv32e40p_lvt/cv32e40p_register_file_ff.sv" > "$W/rf_new.sv"
verilator --binary --timing -O3 -Wno-fatal -Wno-lint -Wno-style --top-module tb_cv -Mdir "$W/obj_cv" \
    "$W/rf_orig.sv" "$W/rf_new.sv" "$H/tb_cv_lvt.sv" -o s > "$W/cv.log" 2>&1 || { tail -20 "$W/cv.log"; exit 1; }
"$W/obj_cv/s"
