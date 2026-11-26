#!/usr/bin/env python3
"""Write a slang/Verilator file list for one design.
    flist.py bundle <bundle dir> <out.f>       from a bundle made by tools/mkbundle.py
    flist.py template <corpus/x.f> <out.f>     from a corpus template (@TP@ = third_party)"""
import os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
kind, src, out = sys.argv[1:4]
if kind == "bundle":
    rtl = os.path.join(os.path.abspath(src), "rtl")
    lines = ["+incdir+" + rtl] + [os.path.join(rtl, l.strip()) for l in open(os.path.join(src, "files.txt")) if l.strip()]
else:
    tp = os.path.join(ROOT, "third_party")
    lines = [l.rstrip("\n").replace("@TP@", tp) for l in open(src)]
os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
open(out, "w").write("\n".join(lines) + "\n")
