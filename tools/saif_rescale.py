#!/usr/bin/env python3
"""Rescale a SAIF file's time unit (for example fs -> ns) so power tools read toggle rates correctly.
usage: python3 saif_rescale.py in.saif out.saif
Divides DURATION, T0, T1, TX, TZ, TB by the factor between the file's TIMESCALE and 1 ns.
Toggle counts (TC, IG) are counts, not times, and are left unchanged."""
import re, sys
src, dst = sys.argv[1], sys.argv[2]
unit = {"s": 1e9, "ms": 1e6, "us": 1e3, "ns": 1.0, "ps": 1e-3, "fs": 1e-6}
txt = open(src).read()
m = re.search(r"\(TIMESCALE\s+(\d+)\s*(\w+)\s*\)", txt)
mult, u = int(m.group(1)), m.group(2).lower()
f = mult * unit[u]            # one file time step in ns
txt = txt.replace(m.group(0), "(TIMESCALE 1 ns)")
def sc(mm):
    return "(%s %d)" % (mm.group(1), round(int(mm.group(2)) * f))
txt, n = re.subn(r"\((DURATION|T0|T1|TX|TZ|TB)\s+(\d+)\)", sc, txt)
open(dst, "w").write(txt)
d = re.search(r"\(DURATION\s+(\d+)\)", txt).group(1)
print(f"{src}: timescale was {mult} {u}, {n} time values rescaled, duration now {d} ns")
