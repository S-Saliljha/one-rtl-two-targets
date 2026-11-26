# One RTL, Two Targets

Code, scripts and results for the paper

> **One RTL, Two Targets: Target-Specific Register-File Rewriting for Open-Source RISC-V Cores on FPGA and ASIC**
> Shreyanshu Salil Jha, Department of Electrical and Electronics Engineering, BITS Pilani, 2026.

The study takes open-source RV32IM cores from the same RTL through an FPGA flow (AMD/Xilinx Zynq-7020,
Vivado) and a full ASIC flow (Cadence Genus/Innovus, generic 45 nm library), and shows that the best way to
write a core's register file differs between the two targets. It includes a rule-based tool that finds
target-hostile register-file code in SystemVerilog, rewrites it, and a formal proof that each LUT-RAM rewrite
is equivalent to the original.

**Main results** (details in [`results/README.md`](results/README.md))

| | FPGA (Zynq-7020) | ASIC (45 nm, 400 MHz) |
|---|---|---|
| Gated-latch register file (Ibex, CVE2, CV32E40P) | clock rate −27 to −31% | energy per CoreMark iteration −29 to −41% |
| LUT-RAM rewrite, one write port (SCR1, CVE2) | flip-flops −43 to −61%, SCR1 clock rate +25% | area −4%, power −8 to −11% |
| LUT-RAM rewrite, two write ports (CV32E40P) | flip-flops −46%, dynamic power −26% | area +19%, power +35% |

## Repository layout

```
third_party/fetch.sh   pinned upstream commits of every core, CoreMark and Embench (nothing is copied in)
rtl/wrappers/          one top-level wrapper per core: fixes the configuration used in the study
rtl/patches/           SCR1 configuration and LUT-RAM patches, CV32E40P latch-file fix, prefetch-depth ablations
rtl/fpga/              FPGA clock-gate stand-ins: pass-through, BUFGCE (rule R3), gated-clock conversion
tools/mkbundle.py      collects the sources of one variant into build/<target>/<variant> (see the variant list in it)
tools/rtt/             the detector (rtscan.py), the rewrite rules (rtfix_*.py), corpus file lists, drivers
formal/                proof harnesses and prove_all.py (unbounded equivalence of every LUT-RAM rewrite)
bench/                 CoreMark and Embench-IoT ports (cycle counter, console and exit via memory-mapped I/O)
sim/                   Verilator testbenches: ideal/blocking memory (tb), pipelined (tb_pipelined),
                       latency/interval/outstanding model (memsweep), register-file differential tests (rfeq)
asic/                  Genus, Innovus, gate-level power, slow corner, layout export, Xcelium RTL check (csh/Tcl)
fpga/                  Vivado out-of-context implementation, routed-netlist power, run-to-run sweep; ecp5/ (Yosys + nextpnr)
results/               every number used in the paper, with an index of which script produced it
```

## Requirements

| For | Tools (versions used) |
|---|---|
| Simulation, rewriting, proofs | Verilator 5.020, `riscv64-unknown-elf-gcc` 13.2 with picolibc, Python 3.12 with `pyslang` 12.1, sv2v 0.0.13, Yosys 0.33 |
| ECP5 flow | Yosys 0.33, nextpnr-ecp5 0.6 |
| FPGA flow | Vivado 2026.1 (any edition with the Zynq-7000 family) |
| ASIC flow | Cadence Genus 20.11, Innovus 20.14, Xcelium 20.09 and the gsclib045 library (not redistributable) |

## Quick start (open-source tools only)

```sh
third_party/fetch.sh all                      # upstream sources at the pinned commits
pip install pyslang==12.1.0

# CoreMark on a core and on its rewritten version: identical cycle counts
bench/coremark/build.sh 10 build/sw/coremark_it10
tools/rtt/run_rewrites.sh                     # regenerate every rewritten register file
sim/run.sh scr1      build/sw/coremark_it10/coremark.hex
sim/run.sh scr1_auto build/sw/coremark_it10/coremark.hex

python3 formal/prove_all.py                   # Table V: proofs, and deliberate bugs that must fail
tools/rtt/run_corpus.sh                       # Table VI: the detector on 17 cores
sim/rfeq/run.sh                               # random differential tests of the register files
fpga/ecp5/run.sh                              # Table IV, ECP5 block
sim/memsweep/sweep.sh coremark                # Section IV-A, memory latency
```

`sim/run.sh <variant> <hex> [+ws=N]` builds the bundle and the simulator on first use. CoreMark/MHz is
iterations × 10⁶ / "Total ticks" (one tick is one clock cycle). These are simulation cycle counts for
comparing designs, not official CoreMark scores (see [`THIRD_PARTY.md`](THIRD_PARTY.md)). Gated-latch register files cannot be simulated
in Verilator; they are checked in Xcelium with `asic/rtl_check.csh`.

## The rewriting tool

```sh
python3 tools/rtt/rtscan.py <file list> <top module> [out.json]      # find register files, clock gates, multipliers
python3 tools/rtt/rtfix_r1a.py <file list> <top> <array path> <outdir>      # R1a: unpack array, remove reset
python3 tools/rtt/rtfix_r1c.py <file list> <top> <array path> <outdir>      # R1c: decoded per-register writes -> one array
python3 tools/rtt/rtfix_cv_lvt.py <cv32e40p_register_file_ff.sv> <out.sv>   # R1b: two LUT-RAM banks + live-value table
python3 tools/rtt/rtfix_rf1w.py <register_file_ff.sv> <out.sv>             # R1c, Ibex-family template form
python3 tools/rtt/rtfix_rf_latch.py <register_file_ff.sv> <out.sv> <clock-gate module> <test-enable port>   # latch rule (ASIC)
```

Each rule checks its preconditions on the elaborated design and leaves the file unchanged, with the reason,
when one fails (for example, CV32E40S is refused because its register file resets to an error-checked value).
`tools/rtt/run_rewrites.sh` shows every invocation used in the paper. The tool recognises specific coding
patterns; it is not a general RTL optimiser.

## FPGA flow (Vivado)

```sh
python3 tools/mkbundle.py <variant> fpga build/fpga/<variant>      # for each variant in fpga/run_study.tcl
bench/coremark/build.sh 1 build/sw/coremark_it1
vivado -mode batch -source fpga/run_study.tcl                      # all runs of the paper, or source impl.tcl
```

Variants whose name ends in `_gcc` are synthesised with `-gated_clock_conversion on`.

## ASIC flow (Cadence)

```sh
cp asic/env.csh.example asic/env.csh                                # set tool and library paths
python3 tools/patch_lib_area.py <gsclib045.lef> typical.lib typical_area.lib   # the shipped .lib has zero cell areas
python3 tools/lib2v.py typical_area.lib gsclib045_func.v                       # cell models for gate-level simulation
python3 tools/mkbundle.py <variant> asic $BUNDLES/<variant>
csh asic/run.csh hazard3 2.5 pnr                                    # one variant, 2.5 ns, place and route
csh asic/power.csh hazard3 2.5 build/sw/coremark_it2/coremark.hex  # activity-based power of the layout
nohup csh asic/run_study.csh >& study.log &                         # every Cadence run of the paper
```

## Limitations

- gsclib045 is a generic academic library: compare ASIC numbers with each other, not with silicon.
- Implementation uses the typical corner only; `results/asic_slow_corner.csv` re-times the layouts at the slow corner.
- Power comes from zero-delay simulation (no glitch power) of CoreMark only.
- The formal proofs cover the LUT-RAM rewrites and hold for registers written since reset; the gated-latch
  rewrite is checked by simulation only.
- Memory is a testbench model, not an SRAM macro.



## Licence

The scripts, tools, testbenches and patches in this repository are released under the MIT licence (see
[`LICENSE`](LICENSE)). The cores, CoreMark and Embench keep their own licences (see
[`THIRD_PARTY.md`](THIRD_PARTY.md)) and are only fetched by `third_party/fetch.sh`.

## Citation

See [`CITATION.cff`](CITATION.cff).
