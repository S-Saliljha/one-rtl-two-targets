#!/usr/bin/env python3
"""Fix zero or missing cell 'area' values in a Liberty (.lib) file using cell sizes from a LEF file.

usage: python3 patch_lib_area.py macro.lef in.lib out.lib

- A cell whose area is missing gets a new 'area' line.
- A cell whose area is 0 has that line replaced (no duplicate lines).
- Cells with a non-zero area are left alone.
- New area = LEF width x height (in um^2), scaled by the median ratio seen on
  cells that already have a non-zero area (1.0 if there are none).
"""
import re
import sys

if len(sys.argv) != 4:
    print(__doc__)
    sys.exit(1)

lef_path, lib_in, lib_out = sys.argv[1:4]

# 1. Cell sizes from the LEF file: MACRO <name> ... SIZE <w> BY <h> ;
sizes = {}
current = None
for line in open(lef_path):
    m = re.match(r'\s*MACRO\s+(\S+)', line)
    if m:
        current = m.group(1)
        continue
    m = re.match(r'\s*SIZE\s+([0-9.eE+-]+)\s+BY\s+([0-9.eE+-]+)', line)
    if m and current:
        sizes[current] = float(m.group(1)) * float(m.group(2))
        current = None
print("cells with a size in the LEF file: {}".format(len(sizes)))

# 2. Find the cell blocks in the Liberty file
lines = open(lib_in).read().split('\n')
cell_re = re.compile(r'^\s*cell\s*\(\s*"?([^")\s]+)"?\s*\)\s*\{')
area_re = re.compile(r'^\s*area\s*:\s*"?([0-9.eE+-]+)')

starts = [i for i, l in enumerate(lines) if cell_re.match(l)]
print("cells in the Liberty file: {}".format(len(starts)))
if not starts:
    print("No 'cell (NAME) {' lines found. Send me the first 40 lines of the .lib file.")
    sys.exit(2)

blocks = []   # (start line, name, existing area or None, line index of that area or None)
for k, s in enumerate(starts):
    e = starts[k + 1] if k + 1 < len(starts) else len(lines)
    name = cell_re.match(lines[s]).group(1)
    existing, aidx = None, None
    for j in range(s + 1, e):
        m = area_re.match(lines[j])
        if m:
            existing, aidx = float(m.group(1)), j
            break
    blocks.append((s, name, existing, aidx))

# 3. Unit check on cells that already have a non-zero area
ratios = sorted(ex / sizes[n] for (s, n, ex, a) in blocks
                if ex is not None and ex > 0 and n in sizes and sizes[n] > 0)
ratio = ratios[len(ratios) // 2] if ratios else 1.0
print("cells with a non-zero area already: {}".format(len(ratios)))
print("cells with area 0: {}".format(sum(1 for b in blocks if b[2] == 0)))
print("cells with no area line: {}".format(sum(1 for b in blocks if b[2] is None)))
print("ratio used (library area / LEF area): {:.4f}".format(ratio))

# 4. Replace zero areas, insert missing ones
inserts = {}
replaced = 0
unresolved = []
for (s, name, existing, aidx) in blocks:
    if existing is None or existing == 0:
        if name not in sizes:
            unresolved.append(name)
            continue
        value = sizes[name] * ratio
        if aidx is not None:
            lines[aidx] = re.sub(r'(area\s*:\s*)"?[0-9.eE+-]+"?',
                                 lambda m: m.group(1) + "{:.4f}".format(value),
                                 lines[aidx], count=1)
            replaced += 1
        else:
            inserts[s] = "    area : {:.4f} ;".format(value)

out = []
for i, l in enumerate(lines):
    out.append(l)
    if i in inserts:
        out.append(inserts[i])
open(lib_out, 'w').write('\n'.join(out))

print("areas replaced: {}".format(replaced))
print("areas inserted: {}".format(len(inserts)))
print("cells still without a usable area (no LEF match): {}".format(len(unresolved)))
if unresolved:
    print("  " + " ".join(unresolved[:30]))
lib_names = set(b[1] for b in blocks)
only_lef = sorted(n for n in sizes if n not in lib_names)
print("cells in the LEF but not in the library: {}".format(len(only_lef)))
if only_lef:
    print("  " + " ".join(only_lef[:30]))
print("wrote " + lib_out)
