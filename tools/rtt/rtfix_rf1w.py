#!/usr/bin/env python3
"""Rule R1c (FPGA): single-write-port register file built as one flip-flop register per entry
(per-entry always blocks with reset) -> one unpacked array written from one clocked block,
read directly by address. Register 0 keeps reading as the zero value and is never written.
Preconditions checked on the source: one write port (waddr/wdata/we), per-entry write enables decoded
from that address, reads by address, register 0 constant. Interface and parameters are unchanged.
Usage: rtfix_rf1w.py <register_file_ff.sv> <out.sv>"""
import re, sys
src = open(sys.argv[1]).read()
head_end = src.index(');', src.index('module ')) + 2
body = src[head_end:]
# preconditions (pattern of the Ibex-family flip-flop register file)
need = [r"we_a_dec\[i\]\s*=\s*\(waddr_a_i\s*==\s*5'\(i\)\)\s*\?\s*we_a_i", r"rf_reg_q\[i\]\s*<=\s*WordZeroVal",
        r"rf_reg_q\[i\]\s*<=\s*wdata_a_i", r"assign rf_reg\[0\]\s*=\s*WordZeroVal",
        r"assign rdata_a_o\s*=\s*rf_reg\[raddr_a_i\]", r"assign rdata_b_o\s*=\s*rf_reg\[raddr_b_i\]"]
miss = [p for p in need if not re.search(p, body)]
if miss:
    sys.exit('precondition failed: ' + '; '.join(miss))
has_c = 'rdata_c_o' in src[:head_end]
has_x = 'XInterface' in src[:head_end]
new = """

  localparam int unsigned ADDR_WIDTH = RV32E ? 4 : 5;
  localparam int unsigned NUM_WORDS  = 2**ADDR_WIDTH;

  // Registers 1..NUM_WORDS-1 in one array without reset, written by one port: maps to LUT RAM.
  // Register 0 is never written and reads as WordZeroVal.
  logic [DataWidth-1:0] mem [NUM_WORDS];

  logic we_ok;
  assign we_ok = we_a_i && (waddr_a_i != '0) && (32'(waddr_a_i) < NUM_WORDS);

  always_ff @(posedge clk_i) begin : rf_write
    if (we_ok) mem[waddr_a_i[ADDR_WIDTH-1:0]] <= wdata_a_i;
  end

  // reads: direct array reads by address (one per port), register 0 and out-of-range read as zero
  assign rdata_a_o = (raddr_a_i == '0 || 32'(raddr_a_i) >= NUM_WORDS) ? WordZeroVal : mem[raddr_a_i[ADDR_WIDTH-1:0]];
  assign rdata_b_o = (raddr_b_i == '0 || 32'(raddr_b_i) >= NUM_WORDS) ? WordZeroVal : mem[raddr_b_i[ADDR_WIDTH-1:0]];
"""
if has_c:
    rc = "((raddr_c_i == '0 || 32'(raddr_c_i) >= NUM_WORDS) ? WordZeroVal : mem[raddr_c_i[ADDR_WIDTH-1:0]])"
    new += "  assign rdata_c_o = %s;\n" % (("XInterface ? " + rc + " : '0") if has_x else rc)
new += """
  // Unused inputs: the reset is no longer needed by the storage.
  logic unused_rst_test;
  assign unused_rst_test = rst_ni ^ test_en_i;

endmodule
"""
open(sys.argv[2], 'w').write(src[:head_end] + new)
print('rewrote', sys.argv[1], '->', sys.argv[2])
