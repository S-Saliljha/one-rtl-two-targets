#!/usr/bin/env python3
"""rtscan: find technology-sensitive structures in processor RTL.

Reports, per design:
  R1/R2  storage arrays (register files, FIFOs, small memories): how they are declared, written and reset,
         and whether Vivado can map them to LUT RAM; flip-flop banks built in generate loops.
  R3     clock-gating cells (latch + AND on a clock).
  R4     multipliers wider than 16 bits.
  R6     depth parameters of instruction-fetch buffers.
Usage: rtscan.py <file list> <top module> [json out]
"""
import json, re, sys
from collections import defaultdict
import pyslang
from pyslang import ast, driver


def compile_design(flist, top):
    d = driver.Driver()
    d.addStandardArgs()
    d.parseCommandLine(f"slang -f {flist} --top {top} --ignore-unknown-modules -Wnone -DSYNTHESIS",
                       driver.CommandLineOptions())
    d.processOptions()
    d.parseAllSources()
    return d.createCompilation()


def root_symbol(expr):
    """Strip selects/member accesses from an lvalue; return (symbol, number of select levels)."""
    depth = 0
    while True:
        k = expr.kind
        if k == ast.ExpressionKind.RangeSelect and expr.type.bitWidth == expr.value.type.bitWidth:
            expr = expr.value          # x[W-1:0] on a W-bit x is the whole variable, not a select
        elif k in (ast.ExpressionKind.ElementSelect, ast.ExpressionKind.RangeSelect):
            expr = expr.value; depth += 1
        elif k == ast.ExpressionKind.MemberAccess:
            expr = expr.value
        elif k == ast.ExpressionKind.Conversion:
            expr = expr.operand
        elif k == ast.ExpressionKind.NamedValue:
            return expr.symbol, depth
        else:
            return None, depth


def array_shape(t):
    """(entries, entry_bits, kind) for array-like types, else None."""
    t = t.canonicalType
    if t.isUnpackedArray:
        rng = t.range
        n = abs(rng.left - rng.right) + 1
        return n, t.elementType.bitWidth, 'unpacked'
    if t.isPackedArray:
        el = t.elementType.canonicalType
        if el.isPackedArray or el.isStruct or el.bitWidth > 1:
            rng = t.range
            n = abs(rng.left - rng.right) + 1
            return n, el.bitWidth, 'packed'
    return None


def is_reset_condition(cond, name):
    """True if the condition is 'reset asserted' on its own, e.g. !rst_n, ~rst_ni, rst_n==1'b0, rst."""
    n = re.escape(name)
    active_low = name.endswith('n') or name.endswith('_ni') or name.endswith('_b') or name.endswith('_l')
    c = cond.strip('()')
    if active_low:
        return bool(re.fullmatch(r"[!~]\(?%s\)?" % n, c) or re.fullmatch(r"%s==(1'b0|'0|0|1'h0)" % n, c))
    return bool(re.fullmatch(r"\(?%s\)?" % n, c) or re.fullmatch(r"%s==(1'b1|1|1'h1)" % n, c))


def uninstantiated(sym):
    """True if the symbol sits in a generate branch or module body that is not elaborated."""
    s = sym
    for _ in range(200):
        if getattr(s, 'isUninstantiated', False):
            return True
        p = s.parentScope
        if p is None:
            return False
        s = p.asSymbol() if hasattr(p, 'asSymbol') else p
    return False



def is_loop_var(expr):
    """True if an index is a for-loop variable: the loop unrolls to constant indices, so it is not an address."""
    if expr.kind != ast.ExpressionKind.NamedValue:
        return False
    syn = expr.symbol.syntax
    return syn is not None and syn.parent is not None and 'ForVariableDeclaration' in str(syn.parent.kind)


def walk(stmt, reset_names, under_reset, out):
    """Collect (lhs expression, under_reset) for every assignment in a statement tree."""
    if stmt is None:
        return
    k = stmt.kind
    SK = ast.StatementKind
    if k == SK.Block:
        walk(stmt.body, reset_names, under_reset, out)
    elif k == SK.List:
        for s in stmt.list:
            walk(s, reset_names, under_reset, out)
    elif k == SK.Timed:
        walk(stmt.stmt, reset_names, under_reset, out)
    elif k == SK.Conditional:
        cond = re.sub(r'\s+', '', ' '.join(str(c.expr.syntax) for c in stmt.conditions))
        is_rst = any(is_reset_condition(cond, r) for r in reset_names)
        walk(stmt.ifTrue, reset_names, under_reset or is_rst, out)
        walk(stmt.ifFalse, reset_names, under_reset, out)
    elif k == SK.Case:
        for it in stmt.items:
            walk(it.stmt, reset_names, under_reset, out)
        walk(stmt.defaultCase, reset_names, under_reset, out)
    elif k in (SK.ForLoop, SK.ForeachLoop, SK.RepeatLoop, SK.WhileLoop):
        walk(stmt.body, reset_names, under_reset, out)
    elif k == SK.ExpressionStatement:
        e = stmt.expr
        if e.kind == ast.ExpressionKind.Assignment:
            out.append((e.left, under_reset))


def scan(flist, top):
    comp = compile_design(flist, top)
    root = comp.getRoot()
    arrays = {}                      # symbol path -> info
    gen_regs = defaultdict(list)     # (scope pattern, name) -> [(path, width, reset)]
    named_regs = defaultdict(list)   # module path + name pattern -> [(path, width, reset)]
    clock_gates = []
    mults = []
    fetch_params = []
    errors = []

    def on_block(blk):
        if blk.procedureKind not in (ast.ProceduralBlockKind.AlwaysFF, ast.ProceduralBlockKind.Always):
            return
        body = blk.body
        if body.kind != ast.StatementKind.Timed or body.timing.kind != ast.TimingControlKind.EventList \
                and body.timing.kind != ast.TimingControlKind.SignalEvent:
            return
        evs = body.timing.events if body.timing.kind == ast.TimingControlKind.EventList else [body.timing]
        edges = [(str(e.expr.syntax).strip(), e.edge) for e in evs if e.kind == ast.TimingControlKind.SignalEvent]
        if not edges or all(ed == ast.EdgeKind.None_ for _, ed in edges):
            return
        clk = edges[0][0]
        async_rst = [n for n, _ in edges[1:]]
        rst_like = async_rst + [n for n in ('rst_n', 'rst_ni', 'rst', 'reset', 'resetn', 'rst_i')]
        assigns = []
        walk(body.stmt, rst_like, False, assigns)
        for lhs, under_rst in assigns:
            sym, depth = root_symbol(lhs)
            if sym is None:
                continue
            shape = array_shape(sym.type)
            path = sym.hierarchicalPath
            if shape and shape[0] >= 4 and shape[0] * shape[1] >= 64:
                a = arrays.setdefault(path, dict(path=path, entries=shape[0], entry_bits=shape[1], decl=shape[2],
                                                 blocks=set(), var_index=False, reset=False, async_reset=False,
                                                 file=str(sym.location), clk=clk))
                a['blocks'].add(blk.hierarchicalPath + '@' + str(blk.location))
                # variable index if the outermost select's selector is not constant
                e = lhs
                while e.kind in (ast.ExpressionKind.ElementSelect, ast.ExpressionKind.RangeSelect,
                                 ast.ExpressionKind.MemberAccess, ast.ExpressionKind.Conversion):
                    if e.kind == ast.ExpressionKind.ElementSelect and e.value.kind == ast.ExpressionKind.NamedValue:
                        if e.selector.constant is None and not is_loop_var(e.selector):
                            a['var_index'] = True
                    e = e.value if e.kind != ast.ExpressionKind.Conversion else e.operand
                if under_rst:
                    a['reset'] = True
                    if async_rst:
                        a['async_reset'] = True
            elif shape is None and depth == 0 and sym.type.bitWidth >= 8:
                # scalar register inside a generate array instance, e.g. g_rf_flops[3].rf_reg_q
                m = re.search(r'\[(\d+)\]', path)
                if m:
                    pat = re.sub(r'\[\d+\]', '[*]', path)
                    gen_regs[pat].append((path, sym.type.bitWidth, under_rst))
                else:
                    # hand-named registers, e.g. reg_r1_q ... reg_r31_q in one module
                    leaf = path.rsplit('.', 1)[-1]
                    if re.search(r'\d', leaf):
                        pat = path.rsplit('.', 1)[0] + '.' + re.sub(r'\d+', '#', leaf)
                        named_regs[pat].append((path, sym.type.bitWidth, under_rst))

    def visitor(o):
        if isinstance(o, ast.GenerateBlockSymbol) and o.isUninstantiated:
            return ast.VisitAction.Skip
        if isinstance(o, ast.InstanceSymbol) and o.body.isUninstantiated:
            return ast.VisitAction.Skip
        if isinstance(o, ast.ProceduralBlockSymbol):
            if not o.hierarchicalPath.startswith(top):
                return ast.VisitAction.Advance
            try:
                on_block(o)
            except Exception as ex:  # keep scanning on unusual constructs
                errors.append(f'{o.hierarchicalPath}: {ex}')
            if o.procedureKind == ast.ProceduralBlockKind.AlwaysLatch or (
                    o.procedureKind == ast.ProceduralBlockKind.Always and 'clk' in str(o.syntax)[:200].lower()
                    and 'posedge' not in str(o.syntax)[:200] and 'negedge' not in str(o.syntax)[:200]):
                inst = o.hierarchicalPath.rsplit('.', 1)[0]
                if re.search(r'clock_gat|clk_gat|\bcg\b|_cg\b|icg', inst.lower() + str(o.location).lower()):
                    clock_gates.append(inst)
        elif isinstance(o, ast.InstanceSymbol):
            nm = o.definition.name.lower()
            if re.search(r'clock_gat|clk_gat|^.*_cg$|icg', nm):
                clock_gates.append(o.hierarchicalPath + ' (' + o.definition.name + ')')
            if re.search(r'prefetch|fetch|ifu', nm):
                for m in o.body.parameters:
                    if isinstance(m, ast.ParameterSymbol) and re.search(r'DEPTH|NUM_REQS|Q_SIZE|SIZE_WORD|ENTRIES', m.name):
                        try:
                            fetch_params.append((o.hierarchicalPath, m.name, str(m.value), m.isLocalParam))
                        except Exception:
                            pass
        elif isinstance(o, ast.BinaryExpression) and o.op == ast.BinaryOperator.Multiply:
            w = o.type.bitWidth
            if w >= 16 and o.left.constant is None and o.right.constant is None:
                mults.append((str(o.sourceRange.start), w))
        return ast.VisitAction.Advance

    root.visit(visitor)

    findings = []
    for a in arrays.values():
        nblk = len(a['blocks'])
        lutram_ok = (a['decl'] == 'unpacked' and not a['reset'] and nblk == 1 and a['var_index'])
        why = []
        if a['decl'] == 'packed': why.append('declared as a packed vector')
        if a['reset']: why.append('reset in the write block')
        if nblk > 1: why.append(f'written from {nblk} separate always blocks (one per entry)')
        if not a['var_index']: why.append('written with constant indices only')
        findings.append(dict(rule='R1', kind='array', path=a['path'], entries=a['entries'], entry_bits=a['entry_bits'],
                             bits=a['entries'] * a['entry_bits'], decl=a['decl'], reset=a['reset'],
                             async_reset=a['async_reset'], write_blocks=nblk, lutram_inferable=lutram_ok,
                             blockers=why, decl_loc=a['file']))
    for pat, regs in gen_regs.items():
        uniq = {}
        for p, w, r in regs:
            uniq[p] = (w, uniq.get(p, (w, False))[1] or r)
        if len(uniq) >= 8:
            findings.append(dict(rule='R1', kind='generate_bank', path=pat, entries=len(uniq),
                                 entry_bits=next(iter(uniq.values()))[0],
                                 bits=sum(w for w, _ in uniq.values()), reset=any(r for _, r in uniq.values()),
                                 lutram_inferable=False,
                                 blockers=['separate registers in a generate loop, not an array']))
    for pat, regs in named_regs.items():
        uniq = {}
        for p, w, r in regs:
            uniq[p] = (w, uniq.get(p, (w, False))[1] or r)
        widths = {w for w, _ in uniq.values()}
        if len(uniq) >= 8 and len(widths) == 1:
            findings.append(dict(rule='R1', kind='named_bank', path=pat, entries=len(uniq),
                                 entry_bits=widths.pop(), bits=sum(w for w, _ in uniq.values()),
                                 reset=any(r for _, r in uniq.values()), lutram_inferable=False,
                                 blockers=['separately named registers, not an array']))
    for cg in sorted(set(clock_gates)):
        findings.append(dict(rule='R3', kind='clock_gate', path=cg))
    for loc, w in sorted(set(mults)):
        findings.append(dict(rule='R4', kind='multiplier', loc=loc, width=w))
    for e in errors[:5]:
        print('  scan warning:', e, file=sys.stderr)
    for path, name, val, local in fetch_params:
        findings.append(dict(rule='R6', kind='fetch_depth', path=path, param=name, value=val, localparam=local))
    return findings


def main():
    flist, top = sys.argv[1], sys.argv[2]
    f = scan(flist, top)
    if len(sys.argv) > 3:
        json.dump(f, open(sys.argv[3], 'w'), indent=1, default=str)
    for x in f:
        if x['rule'] == 'R1':
            st = 'LUT-RAM ok' if x['lutram_inferable'] else 'NOT inferable: ' + '; '.join(x['blockers'])
            print(f"R1 {x['kind']:13s} {x['entries']:3d} x {x['entry_bits']:3d} = {x['bits']:5d} bits  reset={x['reset']!s:5s} {x['path']}\n      -> {st}")
        elif x['rule'] == 'R3':
            print(f"R3 clock gate  {x['path']}")
        elif x['rule'] == 'R4':
            print(f"R4 multiplier  {x['width']} bits at {x['loc']}")
        elif x['rule'] == 'R6':
            print(f"R6 fetch depth {x['param']}={x['value']} ({'localparam' if x['localparam'] else 'parameter'}) in {x['path']}")


if __name__ == '__main__':
    main()
