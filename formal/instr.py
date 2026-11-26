# Proof-only copy of a module: rename it and add an output port dbg_o that shows the
# register file's logical contents (what a read of each register would return).
# usage: instr.py in.v out.v newname width 'body text (assigns to dbg_o)'
import sys, re
src, dst, name, width, body = sys.argv[1:6]
t = open(src).read()
m = re.search(r'^module\s+(\w+)\s*(#\s*\(.*?\)\s*)?\(', t, re.S | re.M)
t = t[:m.start(1)] + name + t[m.end(1):]
# end of the port list: first ");" after the module header
i = t.index(');', m.end())
t = t[:i] + ',\n\tdbg_o\n' + t[i:]
j = t.index(';', i) + 1
t = t[:j] + f'\n\toutput wire [{width}-1:0] dbg_o;' + t[j:]
k = t.rindex('endmodule')
t = t[:k] + body + '\n' + t[k:]
open(dst, 'w').write(t)
