#!/usr/bin/env python3
"""Rule R1a (FPGA): make a register array mappable to LUT RAM.

Applies to an array written from a single clocked block with a variable index. Two edits:
  1. a packed array  `T [N] name;`  becomes the unpacked array  `T name [N];`  (same element type)
  2. a reset branch that only clears this array is removed, and the block becomes clock-only.
Each edit is made only if its precondition holds; otherwise the tool reports why and leaves the file alone.
Usage: rtfix_r1a.py <file list> <top> <array hierarchical path> <out dir> [--no-address-check]
  --no-address-check skips the address-write precondition (only to reproduce the Snitch case in the paper,
  where the rewrite is equivalent but does not give LUT RAM).
"""
import os, re, shutil, sys
from pyslang import ast
from rtscan import compile_design, root_symbol, is_loop_var


def main(flist, top, apath, outdir, *opts):
    comp = compile_design(flist, top)
    sm = comp.sourceManager
    var, blocks = None, []

    def v(o):
        nonlocal var
        if isinstance(o, ast.GenerateBlockSymbol) and o.isUninstantiated:
            return ast.VisitAction.Skip
        if isinstance(o, ast.VariableSymbol) and o.hierarchicalPath == apath:
            var = o
        if isinstance(o, ast.ProceduralBlockSymbol) and o.body.kind == ast.StatementKind.Timed:
            hit = []
            def find(e):
                if isinstance(e, ast.Expression) and e.kind == ast.ExpressionKind.Assignment:
                    s, _ = root_symbol(e.left)
                    if s is not None and s.hierarchicalPath == apath:
                        hit.append(e)
                return ast.VisitAction.Advance
            o.visit(find)
            if hit:
                blocks.append(o)
        return ast.VisitAction.Advance

    comp.getRoot().visit(v)
    if var is None:
        sys.exit(f'array {apath} not found')
    if len(blocks) != 1:
        sys.exit(f'{apath}: written from {len(blocks)} blocks; rule R1a needs exactly one (see rule R1b)')
    blk = blocks[0]

    # precondition: at least one write uses a real address (not a constant or a for-loop variable);
    # otherwise the array is a bank of registers and unpacking it will not give LUT RAM (see rule R1c)
    addr_write = []
    def idx(e):
        if isinstance(e, ast.Expression) and e.kind == ast.ExpressionKind.Assignment:
            l = e.left
            while l.kind in (ast.ExpressionKind.RangeSelect, ast.ExpressionKind.MemberAccess, ast.ExpressionKind.Conversion):
                l = l.value if l.kind != ast.ExpressionKind.Conversion else l.operand
            if l.kind == ast.ExpressionKind.ElementSelect and l.selector.constant is None and not is_loop_var(l.selector):
                s, _ = root_symbol(l)
                if s is not None and s.hierarchicalPath == apath:
                    addr_write.append(e)
        return ast.VisitAction.Advance
    blk.visit(idx)
    if not addr_write and '--no-address-check' not in opts:
        sys.exit(f'{apath}: never written through an address (only constant or loop indices); '
                 'rule R1a would not give LUT RAM (see rule R1c)')

    path = sm.getFullPath(var.location.buffer)
    text = open(path).read()
    edits = []   # (start, end, new text)

    # 1. declaration: unpack the outermost packed dimension
    off = var.location.offset
    ls = text.rfind('\n', 0, off) + 1
    le = text.find(';', off) + 1
    decl = text[ls:le]
    m = re.match(r'^(\s*)(.*?)\s*((?:\[[^\]]*\]\s*)+)\b(%s)\s*;$' % re.escape(var.name), decl, re.S)
    t = var.type.canonicalType
    if t.isPackedArray and m:
        indent, base, dims, name = m.groups()
        dl = re.findall(r'\[[^\]]*\]', dims)
        new = f"{indent}{base} {''.join(dl[1:])} {name} {dl[0]};".replace('  ', ' ')
        edits.append((ls, le, new))
        print(f'  unpack: {decl.strip()}  ->  {new.strip()}')
    elif t.isPackedArray:
        sys.exit(f'{apath}: packed declaration not in a form this rule rewrites: {decl!r}')

    # 2. reset removal
    body = blk.body
    timing = body.timing
    evs = timing.events if timing.kind == ast.TimingControlKind.EventList else [timing]
    if len(evs) > 1:
        clk = str(evs[0].expr.syntax).strip()
        stmt = body.stmt
        if stmt.kind == ast.StatementKind.Block:
            stmt = stmt.body
        if stmt.kind != ast.StatementKind.Conditional or stmt.ifFalse is None:
            sys.exit(f'{apath}: reset block is not "if (reset) ... else ..."; not rewritten')
        # precondition: the reset branch assigns this array and nothing else
        others = []
        def chk(e):
            if isinstance(e, ast.Expression) and e.kind == ast.ExpressionKind.Assignment:
                s, _ = root_symbol(e.left)
                if s is None or s.hierarchicalPath != apath:
                    others.append(str(e.syntax))
            return ast.VisitAction.Advance
        stmt.ifTrue.visit(chk)
        if others:
            sys.exit(f'{apath}: reset branch also resets {others}; not rewritten')
        s = blk.syntax.sourceRange
        bs = text.rfind('always', 0, s.start.offset + 8)
        be = text.rfind('end', bs, s.end.offset + 3) + 3
        orig = text[bs:be]
        normal = str(stmt.ifFalse.syntax).strip()
        kw = 'always_ff' if orig.startswith('always_ff') else 'always'
        new = f"{kw} @(posedge {clk}) begin\n    {normal}\nend"
        edits.append((bs, be, new))
        print(f'  reset removed from write block at {os.path.basename(path)}:{text.count(chr(10), 0, bs) + 1}')

    for st, en, new in sorted(edits, reverse=True):
        text = text[:st] + new + text[en:]
    os.makedirs(outdir, exist_ok=True)
    out = os.path.join(outdir, os.path.basename(path))
    open(out, 'w').write(text)
    print('  wrote', out)


if __name__ == '__main__':
    main(*sys.argv[1:])
