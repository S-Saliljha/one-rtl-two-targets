#!/usr/bin/env python3
"""Rule R1c, general form (FPGA): a register file whose entries are written through a decoded enable
(one always block per entry, or a for loop over the entries) becomes one array written through its
address in one clocked block, which Vivado and Yosys map to LUT RAM. Reads keep their own address
expressions; register 0 keeps its behaviour.

Preconditions (checked on the elaborated design; the file is left alone if any fails):
  * the array is written only as  mem[i] <= <write data of port j>  under the decoded enable of port j,
    plus, optionally, register 0 forced to zero (always, or under a parameter such as ZeroRegZero);
  * the decoded enable of port j is  (waddr[j] == i) ? we[j] : 0  (checked on the decoder text);
  * exactly one write port in the configuration being built (more ports: rule R1b);
  * the reset value of the array is zero (a non-zero reset value may be relied on, e.g. by ECC checks).
Usage: rtfix_r1c.py <file list> <top> <array hierarchical path> <out dir>
"""
import os, re, sys
from pyslang import ast
from rtscan import compile_design, root_symbol

ZERO_LIT = r"(?:'0|\d*'[bdh]0+|0|\{[^{}]*\{1'b0\}\})"


def main(flist, top, apath, outdir):
    comp = compile_design(flist, top)
    sm = comp.sourceManager
    var, writes, blocks = None, [], {}

    def v(o):
        nonlocal var
        if isinstance(o, ast.GenerateBlockSymbol) and o.isUninstantiated:
            return ast.VisitAction.Skip
        if isinstance(o, ast.VariableSymbol) and o.hierarchicalPath == apath:
            var = o
        if isinstance(o, ast.ProceduralBlockSymbol) and o.body.kind == ast.StatementKind.Timed:
            def f(e):
                if isinstance(e, ast.Expression) and e.kind == ast.ExpressionKind.Assignment:
                    s, _ = root_symbol(e.left)
                    if s is not None and s.hierarchicalPath == apath:
                        writes.append((o, e))
                        blocks[o.syntax.sourceRange.start.offset] = o
                return ast.VisitAction.Advance
            o.visit(f)
        return ast.VisitAction.Advance
    comp.getRoot().visit(v)
    if var is None:
        sys.exit(f'array {apath} not found')
    inst = var.parentScope.asSymbol() if hasattr(var.parentScope, 'asSymbol') else var.parentScope
    path = sm.getFullPath(var.location.buffer)
    text = open(path).read()
    name = var.name

    # number of write ports in this configuration
    # decoder shape: we_dec[j][i] = (waddr[j] == i) ? we[j] : 0   (ternary or if/else form)
    dec = re.search(r'(\w+)\s*\[\s*(\w+)\s*\]\s*\[\s*(\w+)\s*\]\s*=\s*\(\s*(\w+)\s*\[\s*\2\s*\]\s*==\s*\3\s*\)\s*\?\s*(\w+)\s*\[\s*\2\s*\]',
                    text) or re.search(
        r'if\s*\(\s*(\w+)\s*\[\s*(\w+)\s*\]\s*==\s*(\w+)\s*\)\s*(?:begin\s*)?(\w+)\s*\[\s*\2\s*\]\s*\[\s*\3\s*\]\s*=\s*(\w+)\s*\[\s*\2\s*\]', text)
    if not dec:
        sys.exit(f'{apath}: no write decoder of the form we_dec[j][i] = (waddr[j] == i) ? we[j] : 0')
    if dec.re.pattern.startswith('if'):
        waddr, dec_name, we = dec.group(1), dec.group(4), dec.group(5)
    else:
        dec_name, waddr, we = dec.group(1), dec.group(4), dec.group(5)

    # number of write ports in this configuration = size of the write-enable port
    ws = inst.find(we) if hasattr(inst, 'find') else None
    if ws is None:
        sys.exit(f'{apath}: write enable {we} not found')
    wt = ws.type.canonicalType
    nwp = wt.range.width if wt.isUnpackedArray else wt.bitWidth
    if nwp != 1:
        sys.exit(f'{apath}: {nwp} write ports; this rule needs one (see rule R1b)')

    # classify every write to the array
    zero_cond, data_port, reset_vals = None, None, []
    for blk, e in writes:
        clean = lambda s: re.sub(r'\s+', ' ', re.sub(r'//[^\n]*|/\*.*?\*/', '', s, flags=re.S)).strip()
        lhs, rhs = clean(str(e.left.syntax)), clean(str(e.right.syntax))
        # find the enclosing condition text by looking at the statement source around the assignment
        st = e.sourceRange.start.offset
        ctx = text[max(0, st - 300):st]
        if re.fullmatch(r'%s\s*(<=|=)?' % re.escape(name), lhs.split('<=')[0].strip()) or lhs == name:
            reset_vals.append(rhs)                      # whole-array assignment: reset
            continue
        m0 = re.fullmatch(r'%s\s*\[\s*0\s*\]' % re.escape(name), lhs)
        if m0:
            if not re.fullmatch(ZERO_LIT, rhs):
                sys.exit(f'{apath}: register 0 is written with {rhs!r}; not rewritten')
            last_if = re.findall(r'if\s*\(([^()]*(?:\([^()]*\))?[^()]*)\)\s*(?:begin)?\s*$', ctx)
            cond = last_if[-1].strip() if last_if else ''
            if re.search(r'rst', cond):
                reset_vals.append(rhs)
            elif cond and re.fullmatch(r'\w+', cond):
                zero_cond = zero_cond or cond           # e.g. ZeroRegZero
            else:
                zero_cond = "1'b1"                      # register 0 forced to zero on every clock
            continue
        mi = re.fullmatch(r'%s\s*\[\s*(\w+)\s*\]' % re.escape(name), lhs)
        if mi and re.search(r'rst', ctx.split('\n')[-2] if ctx.count('\n') > 1 else ctx) and re.fullmatch(ZERO_LIT, rhs):
            reset_vals.append(rhs)
            continue
        if mi and re.fullmatch(r'(\w+)\s*\[\s*\w+\s*\]', rhs) and re.search(r'%s\s*\[\s*\w+\s*\]\s*\[\s*%s\s*\]' % (dec_name, mi.group(1)), ctx):
            data_port = re.match(r'(\w+)', rhs).group(1)
            continue
        if mi and re.fullmatch(ZERO_LIT, rhs):
            reset_vals.append(rhs)
            continue
        sys.exit(f'{apath}: write {lhs} <= {rhs} is not of the decoded-enable form; not rewritten')
    bad = [r for r in reset_vals if not re.fullmatch(ZERO_LIT, r)]
    if bad:
        sys.exit(f'{apath}: reset value {bad[0]!r} is not zero (it may be relied on, e.g. by ECC checks); not rewritten')
    if data_port is None:
        sys.exit(f'{apath}: no decoded-enable data write found')
    zero = zero_cond or "1'b0"

    # declaration -> unpacked, element type kept
    off = var.location.offset
    ls = text.rfind('\n', 0, off) + 1
    le = text.find(';', off) + 1
    decl = text[ls:le]
    t = var.type.canonicalType
    nwords = t.range.width if hasattr(t, 'range') else None
    md = re.match(r'^(\s*)(logic|reg|bit)?\s*((?:\[[^\]]*\]\s*)+)?\s*%s\s*((?:\[[^\]]*\]\s*)*);\s*$' % re.escape(name), decl)
    if not md:
        sys.exit(f'{apath}: declaration not in a form this rule rewrites: {decl!r}')
    indent, kw, pdims, udims = md.groups()
    pd = re.findall(r'\[[^\]]*\]', pdims or '')
    ud = re.findall(r'\[[^\]]*\]', udims or '')
    if ud:                                   # already unpacked: T [W] mem [N]
        words_dim, elem = ud[0], ''.join(pd)
    else:                                    # packed: T [N][W] mem
        words_dim, elem = pd[0], ''.join(pd[1:])
    nw = re.sub(r'^\[\s*|\s*-\s*1\s*:\s*0\s*\]$|\s*\]$', '', words_dim)
    if ':' in nw:
        sys.exit(f'{apath}: entry range {words_dim} not of the form [N] or [N-1:0]')
    new_decl = f"{indent}logic {elem} {name} [{nw}];  // LUT RAM: written through its address (rule R1c)"

    # write blocks -> one clocked block
    edits = [(ls, le, new_decl)]
    clk = None
    for off0, blk in sorted(blocks.items()):
        ev = blk.body.timing
        evs = ev.events if ev.kind == ast.TimingControlKind.EventList else [ev]
        clk = clk or str(evs[0].expr.syntax).strip()
        s = blk.syntax.sourceRange
        bs = text.rfind('always', 0, s.start.offset + 8)
        be = s.end.offset
        # if the block is the only statement of a generate-for, remove the whole loop
        gl = text.rfind('for', 0, bs)
        pre = text[gl:bs]
        if re.match(r'for\s*\(\s*(genvar\s+)?\w+\s*=\s*\w+\s*;[^;]*;[^)]*\)\s*(begin(\s*:\s*\w+)?)?\s*$', pre, re.S):
            m_end = re.match(r'\s*end\b(\s*//[^\n]*)?', text[be:])
            if m_end:
                bs, be = gl, be + m_end.end()
        edits.append((bs, be, None))
    edits.sort()
    w = edits[1][0]
    write = (f"always_ff @(posedge {clk}) begin : {name}_write  // rule R1c\n"
             f"    if ({we}[0] && ({waddr}[0] < {nw}) && !({zero} && {waddr}[0] == '0))\n"
             f"      {name}[{waddr}[0]] <= {data_port}[0];\n"
             f"  end")
    out = text
    for st, en, new in sorted(edits, reverse=True):
        rep = new if new is not None else (write if st == w else '')
        out = out[:st] + rep + out[en:]

    # reads: register 0 keeps reading as zero
    def fix_reads(src):
        res, i = [], 0
        for m in re.finditer(r'assign\s+[^;]*;', src):
            seg = m.group(0)
            def rr(mm):
                start = mm.end()
                depth, k = 1, start
                while depth:
                    depth += {'[': 1, ']': -1}.get(seg[k], 0); k += 1
                idx = seg[start:k - 1]
                return None, start - len(mm.group(0)), k, idx
            pos, new_seg = 0, ''
            for mm in re.finditer(r'\b%s\s*\[' % re.escape(name), seg):
                if mm.start() < pos:
                    continue
                _, s0, s1, idx = rr(mm)
                new_seg += seg[pos:s0] + f"(({zero}) && ({idx}) == '0 ? '0 : {name}[{idx}])"
                pos = s1
            new_seg += seg[pos:]
            res.append(src[i:m.start()] + new_seg); i = m.end()
        return ''.join(res) + src[i:]
    if zero != "1'b0":
        out = fix_reads(out)
    os.makedirs(outdir, exist_ok=True)
    dst = os.path.join(outdir, os.path.basename(path))
    open(dst, 'w').write(out)
    print(f'  {apath}: {nw} entries, write port {waddr}/{data_port}/{we}, register 0 zero when {zero}')
    print('  wrote', dst)


if __name__ == '__main__':
    main(*sys.argv[1:5])
