# Third-party code

This repository contains no upstream source code. Every processor core, library
and benchmark below is downloaded at a fixed commit by `third_party/fetch.sh`
and stays under its own licence. The table lists what is fetched, where from,
and under which licence.

| Name in `third_party/` | Project | Licence | Fetched by default |
|---|---|---|---|
| `picorv32` | YosysHQ/picorv32 | ISC | yes |
| `ibex` | lowRISC/ibex | Apache-2.0 | yes |
| `hazard3` | Wren6991/Hazard3 | Apache-2.0 | yes |
| `cv32e40p` | openhwgroup/cv32e40p | Solderpad Hardware Licence 0.51 / Apache-2.0 | yes |
| `scr1` | syntacore/scr1 | Apache-2.0 | yes |
| `cve2` | openhwgroup/cve2 | Apache-2.0 | yes |
| `coremark` | eembc/coremark | Apache-2.0 plus the CoreMark Acceptable Use Agreement | yes |
| `embench-iot` | embench/embench-iot | GPL-3.0 | yes |
| `serv` | olofk/serv | ISC | `all` |
| `cv32e40x` | openhwgroup/cv32e40x | Solderpad Hardware Licence 0.51 / Apache-2.0 | `all` |
| `cv32e40s` | openhwgroup/cv32e40s | Solderpad Hardware Licence 0.51 / Apache-2.0 | `all` |
| `snitch_cluster` | pulp-platform/snitch_cluster | Apache-2.0 / Solderpad 0.51 | `all` |
| `common_cells` | pulp-platform/common_cells | Solderpad Hardware Licence 0.51 / Apache-2.0 | `all` |
| `cva5` | openhwgroup/cva5 | Apache-2.0 | `all` |
| `darkriscv` | darklife/darkriscv | BSD-3-Clause | `all` |
| `biriscv` | ultraembedded/biriscv | Apache-2.0 | `all` |
| `uriscv` | ultraembedded/riscv | BSD-3-Clause | `all` |
| `kronos` | SonalPinto/kronos | Apache-2.0 | `all` |
| `steel-core` | rafaelcalcada/steel-core | MIT | `all` |
| `Cores-VeeR-EL2` | chipsalliance/Cores-VeeR-EL2 | Apache-2.0 | `all` |

The exact commit of each project is written in `third_party/fetch.sh`.
Where two licences are listed, the repository carries both and each file names its own in an
`SPDX-License-Identifier` line. Always check the licence file in the fetched copy; the table is a summary.

## Files in this repository derived from upstream code

These files are covered by this repository's MIT licence for the parts written
here, and by the upstream licence for any upstream text they contain.

- `rtl/patches/*.patch` and `rtl/patches/ablation/*.patch`: changes to SCR1,
  CV32E40P, Ibex and CVE2 source files. A patch contains short pieces of the
  upstream file as context, so it carries that project's licence.
- `rtl/fpga/*/`: FPGA replacements for the clock-gate cells of Ibex/CVE2
  (`prim_clock_gating`, `cve2_clock_gate`) and CV32E40P
  (`cv32e40p_clock_gate`). The module names and ports match the upstream cells.
- `rtl/wrappers/*`: top-level wrappers that instantiate the upstream cores.
- `bench/coremark/core_portme.[ch]`: follow the CoreMark barebones port
  template (EEMBC, Apache-2.0).
- `build/rewrites/`, made by `tools/rtt/run_rewrites.sh`: rewritten copies of
  upstream register files. They are generated on your machine and are not
  stored in this repository.

## CoreMark results

The CoreMark Acceptable Use Agreement restricts what may be called a
"CoreMark score". The results here are raw cycle counts from simulation, used
to compare designs with each other. They are not official CoreMark scores and
should not be reported as such.
