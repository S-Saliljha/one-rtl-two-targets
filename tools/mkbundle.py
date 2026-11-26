#!/usr/bin/env python3
"""Collect the sources of one core variant into a self-contained folder.

    tools/mkbundle.py <variant> <target> <outdir>

target is asic (also used for simulation) or fpga (latch-based clock gates
replaced by pass-throughs, or by BUFGCE / gated-clock-conversion versions for
the *_cg / *_gcc variants). The folder gets rtl/, files.txt (compile order)
and top.txt, which is what the ASIC, FPGA and simulation scripts read.

Variants marked "rewrite" use files produced by the rewriting tool; run
tools/rtt/run_rewrites.sh first (it writes build/rewrites/<variant>/).
"""
import os, shutil, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TP = os.path.join(ROOT, "third_party")
WR = os.path.join(ROOT, "rtl", "wrappers")

IBEX_PRIM = ["prim_assert.sv", "prim_util_pkg.sv", "prim_mubi_pkg.sv", "prim_secded_pkg.sv",
             "prim_cipher_pkg.sv", "prim_count_pkg.sv"]
IBEX_PRIM_RTL = ["prim_count.sv", "prim_lfsr.sv", "prim_onehot_check.sv", "prim_onehot_enc.sv",
                 "prim_sec_anchor_buf.sv", "prim_sec_anchor_flop.sv", "prim_ram_1p_scr.sv",
                 "prim_prince.sv", "prim_subst_perm.sv"]
IBEX_PRIM_GEN = ["prim_ram_1p_pkg.sv", "prim_and2.sv", "prim_buf.sv", "prim_flop.sv", "prim_flop_en.sv",
                 "prim_clock_gating.sv", "prim_clock_mux2.sv", "prim_ram_1p.sv", "prim_xor2.sv",
                 "prim_clock_buf.sv", "prim_clock_inv.sv"]
IBEX_RTL = ["ibex_pkg.sv", "ibex_alu.sv", "ibex_branch_predict.sv", "ibex_compressed_decoder.sv",
            "ibex_controller.sv", "ibex_counter.sv", "ibex_cs_registers.sv", "ibex_csr.sv",
            "ibex_decoder.sv", "ibex_dummy_instr.sv", "ibex_ex_block.sv", "ibex_fetch_fifo.sv",
            "ibex_icache.sv", "ibex_id_stage.sv", "ibex_if_stage.sv", "ibex_load_store_unit.sv",
            "ibex_multdiv_fast.sv", "ibex_multdiv_slow.sv", "ibex_pmp.sv", "ibex_prefetch_buffer.sv",
            "ibex_register_file_ff.sv", "ibex_register_file_latch.sv", "ibex_register_file_fpga.sv",
            "ibex_wb_stage.sv", "ibex_core.sv", "ibex_lockstep.sv", "ibex_top.sv"]


def ibex_files():
    p = os.path.join(TP, "ibex", "vendor", "lowrisc_ip", "ip", "prim", "rtl")
    g = os.path.join(TP, "ibex", "vendor", "lowrisc_ip", "ip", "prim_generic", "rtl")
    r = os.path.join(TP, "ibex", "rtl")
    srcs = [os.path.join(p, f) for f in IBEX_PRIM]
    srcs += [os.path.join(g, "prim_ram_1p_pkg.sv")]
    srcs += [os.path.join(p, f) for f in IBEX_PRIM_RTL]
    srcs += [os.path.join(g, f) for f in IBEX_PRIM_GEN if f != "prim_ram_1p_pkg.sv"]
    srcs += [os.path.join(r, f) for f in IBEX_RTL]
    headers = [os.path.join(p, f) for f in os.listdir(p) if f.endswith(".svh") or f == "prim_flop_macros.sv"]
    dv = os.path.join(TP, "ibex", "vendor", "lowrisc_ip", "dv", "sv", "dv_utils")
    headers += [os.path.join(dv, f) for f in os.listdir(dv) if f.endswith(".svh")]
    return srcs, headers


def hazard3_files():
    h = os.path.join(TP, "hazard3", "hdl")
    srcs = [os.path.join(h, l.split()[1]) for l in open(os.path.join(h, "hazard3.f")) if l.startswith("file ")]
    headers = [os.path.join(h, f) for f in os.listdir(h) if f.endswith(".vh")]
    return srcs, headers


def cv32e40p_files():
    d = os.path.join(TP, "cv32e40p")
    srcs, inc = [], []
    for l in open(os.path.join(d, "cv32e40p_manifest.flist")):
        l = l.strip().replace("${DESIGN_RTL_DIR}", os.path.join(d, "rtl"))
        if l.startswith("+incdir+"):
            inc.append(l[8:])
        elif l and not l.startswith("//") and "tb_wrapper" not in l and "tracer_pkg" not in l:
            srcs.append(os.path.normpath(l))
    headers = [os.path.join(i, f) for i in inc if os.path.isdir(i) for f in os.listdir(i) if f.endswith((".svh", ".sv"))
               and "pkg" not in f]
    return srcs, headers


def scr1_files(tmp, patches):
    src = os.path.join(TP, "scr1", "src")
    work = os.path.join(tmp, "scr1")
    shutil.copytree(os.path.join(TP, "scr1"), work, ignore=shutil.ignore_patterns(".git"))
    for p in patches:
        subprocess.run(["patch", "-s", "-p1", "-d", work, "-i", os.path.join(ROOT, "rtl", "patches", p)], check=True)
    s = os.path.join(work, "src")
    srcs = [os.path.join(s, l.strip()) for l in open(os.path.join(s, "core.files")) if l.strip()]
    headers = [os.path.join(s, "includes", f) for f in os.listdir(os.path.join(s, "includes"))]
    return srcs, headers


CVE2_RTL = ["cve2_pkg.sv", "cve2_alu.sv", "cve2_compressed_decoder.sv", "cve2_controller.sv",
            "cve2_counter.sv", "cve2_csr.sv", "cve2_pmp.sv", "cve2_cs_registers.sv", "cve2_decoder.sv",
            "cve2_ex_block.sv", "cve2_id_stage.sv", "cve2_if_stage.sv", "cve2_load_store_unit.sv",
            "cve2_multdiv_slow.sv", "cve2_multdiv_fast.sv", "cve2_prefetch_buffer.sv", "cve2_fetch_fifo.sv",
            "cve2_register_file_ff.sv", "cve2_wb.sv", "cve2_core.sv", "cve2_clock_gate.sv", "cve2_top.sv"]


def cve2_files():
    d = os.path.join(TP, "cve2")
    p = os.path.join(d, "vendor", "lowrisc_ip", "ip", "prim", "rtl")
    srcs = [os.path.join(p, "prim_util_pkg.sv"), os.path.join(p, "prim_ram_1p_pkg.sv")]
    srcs += [os.path.join(d, "rtl", f) for f in CVE2_RTL]
    headers = [os.path.join(p, f) for f in os.listdir(p) if f.endswith(".svh")] + [os.path.join(p, "prim_assert.sv")]
    headers += [os.path.join(d, "vendor", "lowrisc_ip", "dv", "sv", "dv_utils", "dv_fcov_macros.svh"),
                os.path.join(d, "rtl", "cve2_pmp_reset_default.svh")]
    return srcs, headers


def snitchrf_files(kind):
    s = os.path.join(TP, "snitch_cluster", "hw", "snitch", "src")
    cc = os.path.join(TP, "common_cells", "include", "common_cells")
    if kind == "authors":
        return [os.path.join(cc, "registers.svh"), os.path.join(s, "snitch_regfile_fpga.sv")], [], {"common_cells": os.path.dirname(cc) + "/common_cells"}
    return [os.path.join(s, "snitch_regfile_ff.sv")], [], {}


def cvxrf_files():
    d = os.path.join(TP, "cv32e40x", "rtl")
    return [os.path.join(d, "include", "cv32e40x_pkg.sv"), os.path.join(d, "cv32e40x_register_file.sv")], []


RW = os.path.join(ROOT, "build", "rewrites")
ABL = "ablation/"

VARIANTS = {
    "pico":        dict(top="pico_syn_top", wrapper="pico_syn_top.v"),
    "ibex":        dict(top="ibex_syn_top", wrapper="ibex_syn_top.sv"),
    # latch register files keep their per-word clock gates on the FPGA (a pass-through would break them);
    # the gated_clock attribute only matters for the *_gcc variants, where conversion is switched on
    "ibex_latch":  dict(top="ibex_syn_top", wrapper="ibex_syn_top.sv", defines=["IBEX_RF_LATCH"], fpga_cg="gated_clock"),
    "ibex_fpgarf": dict(top="ibex_syn_top", wrapper="ibex_syn_top.sv", defines=["IBEX_RF_FPGA"]),
    "hazard3":     dict(top="hazard3_syn_top", wrapper="hazard3_syn_top.v"),
    "cv32e40p":    dict(top="cv32e40p_syn_top", wrapper="cv32e40p_syn_top.sv"),
    "scr1":        dict(top="scr1_syn_top", wrapper="scr1_syn_top.sv", patches=["scr1-config.patch"]),
    "scr1_lutrf":  dict(top="scr1_syn_top", wrapper="scr1_syn_top.sv",
                        patches=["scr1-config.patch", "scr1-lutram-regfile.patch"]),
    "cve2":        dict(top="cve2_syn_top", wrapper="cve2_syn_top.sv"),
    # prefetch-depth ablations (Section IV-A)
    "ibex_nr1":    dict(top="ibex_syn_top", wrapper="ibex_syn_top.sv", rtl_patches=[ABL + "ibex_nr1.patch"]),
    "ibex_nr4":    dict(top="ibex_syn_top", wrapper="ibex_syn_top.sv", rtl_patches=[ABL + "ibex_nr4.patch"]),
    "cv32e40p_fd4": dict(top="cv32e40p_syn_top", wrapper="cv32e40p_syn_top.sv", rtl_patches=[ABL + "cv_fd4.patch"]),
    "cv32e40p_fd8": dict(top="cv32e40p_syn_top", wrapper="cv32e40p_syn_top.sv", rtl_patches=[ABL + "cv_fd8.patch"]),
    "scr1_q1":     dict(top="scr1_syn_top", wrapper="scr1_syn_top.sv", patches=["scr1-config.patch"],
                        rtl_patches=[ABL + "scr1_q1.patch"]),
    "scr1_q4":     dict(top="scr1_syn_top", wrapper="scr1_syn_top.sv", patches=["scr1-config.patch"],
                        rtl_patches=[ABL + "scr1_q4.patch"]),
    # register files produced by the rewriting tool (rewrite)
    "scr1_auto":   dict(top="scr1_syn_top", wrapper="scr1_syn_top.sv", patches=["scr1-config.patch"],
                        replace={"scr1_pipe_mprf.sv": "scr1_auto"}),
    "cv32e40p_lvt": dict(top="cv32e40p_syn_top", wrapper="cv32e40p_syn_top.sv",
                         replace={"cv32e40p_register_file_ff.sv": "cv32e40p_lvt"}),
    "cve2_auto":   dict(top="cve2_syn_top", wrapper="cve2_syn_top.sv",
                        replace={"cve2_register_file_ff.sv": "cve2_auto"}),
    "cve2_latch":  dict(top="cve2_syn_top", wrapper="cve2_syn_top.sv", fpga_cg="gated_clock",
                        replace={"cve2_register_file_ff.sv": "cve2_latch"}),
    # the authors' latch register file of CV32E40P (one blocking assignment made non-blocking)
    "cv32e40p_latch": dict(top="cv32e40p_syn_top", wrapper="cv32e40p_syn_top.sv", fpga_cg="gated_clock",
                           swap={"cv32e40p_register_file_ff.sv": "cv32e40p_register_file_latch.sv"},
                           rtl_patches=["cv32e40p-latch-rf-nonblocking.patch"]),
    # FPGA clock-gate mappings (rule R3): BUFGCE, or Vivado gated-clock conversion (fpga target only)
    "ibex_cg":     dict(fpga_only=True, top="ibex_syn_top", wrapper="ibex_syn_top.sv", fpga_cg="bufgce"),
    "cv32e40p_cg": dict(fpga_only=True, top="cv32e40p_syn_top", wrapper="cv32e40p_syn_top.sv", fpga_cg="bufgce"),
    "cve2_cg":     dict(fpga_only=True, top="cve2_syn_top", wrapper="cve2_syn_top.sv", fpga_cg="bufgce"),
    "ibex_gcc":    dict(fpga_only=True, top="ibex_syn_top", wrapper="ibex_syn_top.sv", fpga_cg="gated_clock"),
    "cv32e40p_gcc": dict(fpga_only=True, top="cv32e40p_syn_top", wrapper="cv32e40p_syn_top.sv", fpga_cg="gated_clock"),
    "cve2_gcc":    dict(fpga_only=True, top="cve2_syn_top", wrapper="cve2_syn_top.sv", fpga_cg="gated_clock"),
    # latch register files built for the FPGA (as written, and with gated-clock conversion)
    "ibex_latch_gcc": dict(fpga_only=True, top="ibex_syn_top", wrapper="ibex_syn_top.sv", defines=["IBEX_RF_LATCH"],
                           fpga_cg="gated_clock"),
    "cve2_latch_gcc": dict(fpga_only=True, top="cve2_syn_top", wrapper="cve2_syn_top.sv", fpga_cg="gated_clock",
                           replace={"cve2_register_file_ff.sv": "cve2_latch"}),
    "cv32e40p_latch_gcc": dict(fpga_only=True, top="cv32e40p_syn_top", wrapper="cv32e40p_syn_top.sv", fpga_cg="gated_clock",
                               swap={"cv32e40p_register_file_ff.sv": "cv32e40p_register_file_latch.sv"},
                               rtl_patches=["cv32e40p-latch-rf-nonblocking.patch"]),
    # stand-alone register files (Snitch, CV32E40X)
    "snitchrf_orig":    dict(top="snitchrf_top", wrapper="snitchrf_top.sv"),
    "snitchrf_r1c":     dict(top="snitchrf_top", wrapper="snitchrf_top.sv",
                             replace={"snitch_regfile_ff.sv": "snitchrf_r1c"}),
    "snitchrf_authors": dict(top="snitchrf_top", wrapper="snitchrf_top.sv"),
    "cvxrf_orig":       dict(top="cvxrf_top", wrapper="cvxrf_top.sv"),
    "cvxrf_r1c":        dict(top="cvxrf_top", wrapper="cvxrf_top.sv",
                             replace={"cv32e40x_register_file.sv": "cvxrf_r1c"}),
}
FPGA_CG = {"prim_clock_gating.sv": "prim_clock_gating.sv", "cv32e40p_sim_clock_gate.sv": "cv32e40p_clock_gate.sv",
           "cve2_clock_gate.sv": "cve2_clock_gate.sv"}


def main():
    if len(sys.argv) != 4 or sys.argv[1] not in VARIANTS or sys.argv[2] not in ("asic", "fpga"):
        sys.exit(__doc__ + "\nvariants: " + " ".join(VARIANTS))
    name, target, out = sys.argv[1], sys.argv[2], sys.argv[3]
    v = VARIANTS[name]
    base = name.split("_")[0]
    tmp = os.path.join(out, ".work")
    shutil.rmtree(out, ignore_errors=True)
    os.makedirs(os.path.join(out, "rtl"))
    if base == "pico":
        srcs, headers = [os.path.join(TP, "picorv32", "picorv32.v")], []
    elif base == "ibex":
        srcs, headers = ibex_files()
    elif base == "hazard3":
        srcs, headers = hazard3_files()
    elif base == "cv32e40p":
        srcs, headers = cv32e40p_files()
    elif base == "cve2":
        srcs, headers = cve2_files()
    elif base == "snitchrf":
        srcs, headers, subdirs = snitchrf_files(name.split("_", 1)[1])
    elif base == "cvxrf":
        srcs, headers = cvxrf_files()
    else:
        srcs, headers = scr1_files(tmp, v.get("patches", []))
    for b, n in v.get("swap", {}).items():
        srcs = [os.path.join(os.path.dirname(s), n) if os.path.basename(s) == b else s for s in srcs]

    rtl = os.path.join(out, "rtl")
    if base == "snitchrf":
        for d, srcdir in subdirs.items():
            shutil.copytree(srcdir, os.path.join(rtl, d))
    for h in headers:
        shutil.copy(h, rtl)
    order = []
    for s in srcs:
        b = os.path.basename(s)
        if b in order:
            continue
        shutil.copy(s, os.path.join(rtl, b))
        order.append(b)
    for p in v.get("rtl_patches", []):
        subprocess.run(["patch", "-s", "-p1", "-d", rtl, "-i", os.path.join(ROOT, "rtl", "patches", p)], check=True)
    for b, rw in v.get("replace", {}).items():
        src = os.path.join(RW, rw, b)
        if not os.path.isfile(src):
            sys.exit("%s missing: run tools/rtt/run_rewrites.sh first" % src)
        shutil.copy(src, os.path.join(rtl, b))
    if v.get("fpga_only") and target != "fpga":
        sys.exit("%s is an FPGA-only variant" % name)
    if target == "fpga":
        style = v.get("fpga_cg", "passthrough")
        for b, f in FPGA_CG.items():
            if b in order:
                shutil.copy(os.path.join(ROOT, "rtl", "fpga", style, f), os.path.join(rtl, b))
    with open(os.path.join(WR, v["wrapper"])) as f:
        w = f.read()
    w = "".join("`define %s\n" % d for d in v.get("defines", [])) + w
    with open(os.path.join(rtl, v["wrapper"]), "w") as f:
        f.write(w)
    order.append(v["wrapper"])
    with open(os.path.join(out, "files.txt"), "w") as f:
        f.write("\n".join(order) + "\n")
    with open(os.path.join(out, "top.txt"), "w") as f:
        f.write(v["top"] + "\n")
    shutil.rmtree(tmp, ignore_errors=True)
    print("%s (%s): %d files, top %s" % (name, target, len(order), v["top"]))


if __name__ == "__main__":
    main()
