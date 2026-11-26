"""Layout figure: cell placement of each routed design, register-file storage cells highlighted.
Usage: python3 plot_layouts.py <dir with <core>.def files> <runs dir with <core>_2.5/innovus/inn_out/summary.rpt>
Writes fig_layouts.png/.pdf/.svg in the current directory."""
import re, sys
import matplotlib; matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.collections import PolyCollection
DEFS, RUNS = sys.argv[1], sys.argv[2]
ROWH = 1.71  # gsclib045 row height, um
RF = dict(pico=r'cpuregs', ibex=r'register_file_i', ibex_latch=r'register_file_i', hazard3=r'regs_real_dualport',
          cv32e40p=r'register_file_i', scr1=r'mprf')
NAME = dict(pico='PicoRV32', ibex='Ibex (flip-flop RF)', ibex_latch='Ibex (latch RF)', hazard3='Hazard3', cv32e40p='CV32E40P', scr1='SCR1')
KGE = dict(pico=30.6, ibex=35.2, ibex_latch=30.6, hazard3=27.0, cv32e40p=45.0, scr1=41.0)
def innovus_sizes(c):
    # per-cell-type area as Innovus counts it (LEF footprint), from the routed design's summary report
    rep = open(f'{RUNS}/{c}_2.5/innovus/inn_out/summary.rpt').read()
    d = {}
    for m in re.finditer(r'^\s+(\w+)\s+(\d+)\s+([\d.]+)\s*$', rep, re.M):
        n = int(m.group(2))
        if n: d[m.group(1)] = (float(m.group(3)) / n / ROWH, ROWH)
    return d
def load(c):
    size = innovus_sizes(c)
    t = open(f'{DEFS}/{c}.def').read()
    u = float(re.search(r'UNITS DISTANCE MICRONS (\d+)', t).group(1))
    die = [float(x)/u for x in re.search(r'DIEAREA \( (\d+) (\d+) \) \( (\d+) (\d+) \)', t).groups()]
    core = [float(re.search(rf'FE_CORE_BOX_{k} REAL ([\d.]+)', t).group(1)) for k in ('LL_X','LL_Y','UR_X','UR_Y')]
    comp = t[t.index('\nCOMPONENTS'):t.index('END COMPONENTS')]
    rf, other = [], []
    arf = aoth = 0
    for m in re.finditer(r'-\s+(\S+)\s+(\S+)\s.*?(?:PLACED|FIXED)\s+\(\s*(-?\d+)\s+(-?\d+)\s*\)', comp):
        name, cell, x, y = m.group(1), m.group(2), float(m.group(3))/u, float(m.group(4))/u
        if cell.startswith('FILL') or cell not in size: continue
        w, h = size[cell]
        poly = [(x, y), (x+w, y), (x+w, y+h), (x, y+h)]
        if re.search(RF[c], name): rf.append(poly); arf += w*h
        else: other.append(poly); aoth += w*h
    return die, core, rf, other, arf, aoth
order = ['hazard3', 'pico', 'scr1', 'cv32e40p', 'ibex', 'ibex_latch']
plt.rcParams.update({'font.family': 'serif', 'font.serif': ['Liberation Serif', 'Times New Roman'], 'mathtext.fontset': 'stix', 'font.size': 9, 'pdf.fonttype': 42})
fig, axs = plt.subplots(2, 3, figsize=(3.5, 3.0))
L = 330
stats = {}
for ax, c in zip(axs.flat, order):
    die, core, rf, other, arf, aoth = load(c)
    stats[c] = (arf, aoth, die)
    ax.add_patch(plt.Rectangle((die[0], die[1]), die[2]-die[0], die[3]-die[1], fill=False, lw=0.5, ec='#333333'))
    ax.add_patch(plt.Rectangle((core[0], core[1]), core[2]-core[0], core[3]-core[1], fill=False, lw=0.35, ec='#999999', ls=(0, (3, 2))))
    ax.add_collection(PolyCollection(other, facecolors='#c8c8c8', edgecolors='none'))
    ax.add_collection(PolyCollection(rf, facecolors='#1f5fbf', edgecolors='none'))
    ox = (L - die[2]) / 2; oy = (L - die[3]) / 2
    ax.set_xlim(-ox, L - ox); ax.set_ylim(-oy, L - oy); ax.set_aspect('equal'); ax.axis('off')
    pct = 100 * arf / (arf + aoth)
    ax.set_title(f'{NAME[c]}\n{KGE[c]:.1f} kGE · RF {pct:.0f}%', fontsize=6.5, pad=1.5)
# scale bar in first panel
ax = axs.flat[0]; die = stats['hazard3'][2]
ax.plot([0, 100], [-12, -12], color='#333333', lw=1.0, clip_on=False)
ax.text(50, -22, '100 µm', ha='center', va='top', fontsize=6, clip_on=False)
fig.legend(handles=[plt.Rectangle((0,0),1,1,fc='#1f5fbf'), plt.Rectangle((0,0),1,1,fc='#c8c8c8')],
           labels=['register-file (RF) storage cells, incl. latch clock gates', 'other cells'],
           loc='lower center', ncol=2, frameon=False, fontsize=6, handlelength=1.2, columnspacing=1.0)
plt.subplots_adjust(left=0.01, right=0.99, top=0.92, bottom=0.08, wspace=0.04, hspace=0.22)
for ext in ('png', 'pdf', 'svg'):
    fig.savefig(f'fig_layouts.{ext}', dpi=300 if ext == 'png' else None, facecolor='white')
for c, (arf, aoth, die) in stats.items():
    print(f'{c:11s} rf {arf:8.0f} other {aoth:8.0f} total {arf+aoth:8.0f}  rf% {100*arf/(arf+aoth):5.1f}  die {die[2]:.1f}x{die[3]:.1f}')
