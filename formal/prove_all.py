#!/usr/bin/env python3
"""Unbounded equivalence proofs of the register-file rewrites (paper, Table V).

For each design, the original register file (gold) and the tool's rewrite (gate) are converted to
Verilog with sv2v, given a debug output that shows the logical contents of every register
(dbg_gold.vh / dbg_gate.vh), and placed in a miter (miter*.v). Yosys proves by temporal induction that
every register written since reset holds the same value in both and every read of such a register
returns the same data (prove*.ys). Each design also has a deliberately broken rewrite (mutant),
which must fail. Needs: third_party/fetch.sh all, tools/rtt/run_rewrites.sh, sv2v, yosys.
Usage: formal/prove_all.py            results in build/formal/<design>/ and a summary on stdout
"""
import os, re, shutil, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TP, RW, OUT = (os.path.join(ROOT, d) for d in ("third_party", "build/rewrites", "build/formal"))
HERE = os.path.dirname(os.path.abspath(__file__))
SCR1_INC = os.path.join(ROOT, "build", "asic", "scr1", "rtl")
CVX_PKG = os.path.join(TP, "cv32e40x", "rtl", "include", "cv32e40x_pkg.sv")
SNITCH_FF = os.path.join(TP, "snitch_cluster", "hw", "snitch", "src", "snitch_regfile_ff.sv")


def sv2v(files, inc=None, module=None):
    cmd = ["sv2v"] + (["-I" + inc] if inc else []) + files
    out = subprocess.run(cmd, check=True, capture_output=True, text=True).stdout
    if module:
        out = re.search(r"module %s\b.*?endmodule" % module, out, re.S).group(0) + "\n"
    return out


def swap_lines(a, b):
    def f(t):
        i, j = t.index(a), t.index(b)
        return t[:i] + b + t[i + len(a):j] + a + t[j + len(b):]
    return f


DESIGNS = {
    # name: (gold source, gate source, proofs, mutant (description, edit of gate.v, proof that must fail))
    "scr1_r1a": (
        lambda: sv2v([os.path.join(SCR1_INC, "scr1_arch_types.svh"), os.path.join(SCR1_INC, "scr1_pipe_mprf.sv")], SCR1_INC),
        lambda: sv2v([os.path.join(SCR1_INC, "scr1_arch_types.svh"), os.path.join(RW, "scr1_auto", "scr1_pipe_mprf.sv")], SCR1_INC),
        ["prove.ys"],
        ("read port 2 uses the read-port-1 address",
         lambda t: t.replace("mprf_int[exu2mprf_rs2_addr_i]", "mprf_int[exu2mprf_rs1_addr_i]", 1), "prove.ys")),
    "cve2_r1c": (
        lambda: sv2v([os.path.join(TP, "cve2", "rtl", "cve2_register_file_ff.sv")]),
        lambda: sv2v([os.path.join(RW, "cve2_auto", "cve2_register_file_ff.sv")]),
        ["prove_00.ys", "prove_01.ys", "prove_11.ys"],
        ("read port B drops an address bit",
         lambda t: t.replace("mem[raddr_b_i[ADDR_WIDTH - 1:0]]", "mem[raddr_b_i[ADDR_WIDTH - 2:0]]", 1), "prove_00.ys")),
    "cv32e40p_r1b": (
        lambda: sv2v([os.path.join(TP, "cv32e40p", "rtl", "cv32e40p_register_file_ff.sv")]),
        lambda: sv2v([os.path.join(RW, "cv32e40p_lvt", "cv32e40p_register_file_ff.sv")]),
        ["prove.ys"],
        ("port A wins a same-register write", swap_lines("lvt[wa] <= 1'b0;", "lvt[wb] <= 1'b1;"), "prove.ys")),
    "snitch_r1a": (
        lambda: sv2v([SNITCH_FF]),
        lambda: sv2v([os.path.join(RW, "snitch_r1a_forced", "snitch_regfile_ff.sv")]),
        ["prove.ys"],
        ("register 0 no longer forced to zero",
         lambda t: re.sub(r"if \(ZeroRegZero\)\s*mem\[0\] <= [^;]+;", "", t, count=1), "prove.ys")),
    "snitch_r1c": (
        lambda: sv2v([SNITCH_FF]),
        lambda: sv2v([os.path.join(RW, "snitchrf_r1c", "snitch_regfile_ff.sv")]),
        ["prove.ys", "prove_z0.ys"],
        ("write goes to the neighbouring register",
         lambda t: re.sub(r"mem\[(waddr_i\[[^\]]*\])\] <=", r"mem[\1 ^ 5'd1] <=", t, count=1), "prove.ys")),
    "cv32e40x_r1c": (
        lambda: sv2v([CVX_PKG, os.path.join(TP, "cv32e40x", "rtl", "cv32e40x_register_file.sv")], module="cv32e40x_register_file"),
        lambda: sv2v([CVX_PKG, os.path.join(RW, "cvxrf_r1c", "cv32e40x_register_file.sv")], module="cv32e40x_register_file"),
        ["prove_0.ys", "prove_1.ys"],
        ("write goes to the neighbouring register",
         lambda t: re.sub(r"mem\[(waddr_i\[[^\]]*\])\] <=", r"mem[\1 ^ 5'd1] <=", t, count=1), "prove_0.ys")),
}



def prove(d, ys):
    r = subprocess.run(["yosys", "-q", "-l", ys + ".log", ys], cwd=d, capture_output=True, text=True)
    log = open(os.path.join(d, ys + ".log")).read()
    return "SUCCESS" in log and "FAIL" not in log.split("SUCCESS")[-1]


def main():
    ok = True
    for name, (gold, gate, proofs, mutant) in DESIGNS.items():
        d = os.path.join(OUT, name)
        shutil.rmtree(d, ignore_errors=True)
        shutil.copytree(os.path.join(HERE, name), d)
        for side, src in (("gold", gold), ("gate", gate)):
            body = open(os.path.join(d, "dbg_%s.vh" % side)).read().rstrip("\n")
            raw = os.path.join(d, side + "0.v")
            open(raw, "w").write(src())
            subprocess.run([sys.executable, os.path.join(HERE, "instr.py"), raw, os.path.join(d, side + ".v"),
                            "rf_" + side, "1024", body], check=True)
        for ys in proofs:
            res = prove(d, ys)
            ok &= res
            print("%-14s %-12s %s" % (name, ys, "PROVEN" if res else "NOT PROVEN"))
        desc, edit, ys = mutant
        good = open(os.path.join(d, "gate.v")).read()
        bad = edit(good)
        if bad == good:
            print("%-14s mutant not applied (pattern not found)" % name); ok = False
            continue
        open(os.path.join(d, "gate.v"), "w").write(bad)
        caught = not prove(d, ys)
        open(os.path.join(d, "gate.v"), "w").write(good)
        ok &= caught
        print("%-14s mutant: %s -> %s" % (name, desc, "counterexample found" if caught else "NOT DETECTED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
