# Results

Every number in the paper comes from a file in this folder. Raw tool reports are not included (they
contain library data that cannot be redistributed); the scripts that produced each file are given.

| Paper | File(s) | Produced by |
|---|---|---|
| Table II, baseline ASIC (area, timing, power, energy) | `asic_pnr.csv`, `asic_power_activity.csv`, `asic_synthesis.csv` | `asic/run_study.csh` sections 1, 2, 5 |
| Table II, baseline FPGA (clock rate, LUT, FF, power) | `fpga_sweep.csv` (best of 10–12 runs), `fpga_runs_all.csv`, `fpga_power.csv` | `fpga/run_study.tcl` sections 1, 7 |
| Table II, CoreMark/MHz; Embench | `sim_coremark.csv`, `sim_embench.csv` | `sim/run.sh` |
| Fig. 2, layouts | `fig_layouts.pdf` | `asic/layout_def.tcl`, `tools/plot_layouts.py` |
| Section IV-A, memory latency | `sim_memory_latency_interval.csv`, `sim_memory_ablation_isolation.csv`, `sim_embench_memory.csv`, `sim_inflight_L6.txt` | `sim/memsweep/sweep.sh` |
| Section IV-A, cost of deeper prefetch | `asic_prefetch_variants.csv`, `fpga_prefetch_variants.csv` | `asic/run_study.csh` 4, `fpga/run_study.tcl` 5 |
| Table III, Fig. 3, gated-latch register files | `asic_latch_rf.csv`, `fpga_latch_rf.csv`, `xcelium_rtl_check.csv` | `asic/run_study.csh` 3, 5, 6; `fpga/run_study.tcl` 4 |
| Table IV, Fig. 4, LUT-RAM rewrites | `fpga_rewrites.csv`, `asic_rewrites.csv`, `asic_cve2.csv`, `ecp5_rewrites.csv`, `fpga_rf_modules.csv` | `fpga/run_study.tcl` 2, 6; `asic/run_study.csh` 3; `fpga/ecp5/run.sh` |
| Section III, clock-gate mapping (rule R3) | `fpga_clockgate_variants.csv` | `fpga/run_study.tcl` 3 |
| Table V, formal proofs | `formal_equivalence.txt` | `formal/prove_all.py` |
| Table VI, detector on 17 cores | `scan_corpus.csv`, `scan_corpus_notes.txt`, `scan_corpus/<core>.json` | `tools/rtt/run_corpus.sh` |
| Section IV-F, validity | `asic_slow_corner.csv`, `fpga_power_sens.csv` | `asic/corner.csh`, `fpga/fpga_power_sens.tcl` |

Notes
- FPGA power is dynamic power at 50 MHz from a simulation of the routed netlist (`fpga/power.tcl`), except in
  `fpga_latch_rf.csv` and `fpga_rf_modules.csv`, where it is Vivado's default-activity estimate.
- ASIC power is from zero-delay gate-level simulation of the routed netlist running two CoreMark iterations,
  typical corner, 400 MHz (`asic/power.csh`).
- `fpga_rf_modules.csv` has no result for the Snitch authors' FPGA register file: that Vivado run produced none.
