#!/usr/bin/env python3
"""Rule R1-FPGA for multi-write-port register files: replace a flip-flop register file whose
entries are written from per-entry always blocks by one LUT-RAM bank per write port plus a
live-value table (LVT) of flip-flops that records which bank holds each register's newest value.
Write-port priority is kept: when both ports write the same register, the higher-priority port wins.
Usage: rtfix_cv_lvt.py <cv32e40p_register_file_ff.sv> <out.sv>"""
import re, sys
src = open(sys.argv[1]).read()

# 1. drop the packed integer array
src, n1 = re.subn(r"\n\s*// integer register file\n\s*logic \[\s*NUM_WORDS-1:0\]\[DATA_WIDTH-1:0\] mem;\n",
                  """
  // integer register file: one LUT-RAM bank per write port and a live-value table (LVT)
  logic [DATA_WIDTH-1:0] bank_a[NUM_WORDS];
  logic [DATA_WIDTH-1:0] bank_b[NUM_WORDS];
  logic [ NUM_WORDS-1:0] lvt;  // 1: newest value is in bank_b
""", src)
# 2. reads: x0 reads as zero, otherwise pick the bank the LVT points to
def rd(p):
    a = f"raddr_{p}_i[ADDR_WIDTH-2:0]"
    return (f"  assign rdata_{p}_o = raddr_{p}_i[ADDR_WIDTH-1] ? mem_fp[{a}] :\n"
            f"                     ({a} == '0) ? '0 : (lvt[{a}] ? bank_b[{a}] : bank_a[{a}]);")
src, n2 = re.subn(r"  assign rdata_([abc])_o = raddr_\1_i\[5\] \? mem_fp\[raddr_\1_i\[4:0\]\] : mem\[raddr_\1_i\[4:0\]\];",
                  lambda m: rd(m.group(1)), src)
# 3. writes: replace the mem[0] block and the per-entry generate loop
pat = re.compile(r"    // R0 is nil\n    always_ff @\(posedge clk or negedge rst_n\) begin.*?\n    end\n\n    // loop from 1 to NUM_WORDS-1 as R0 is nil\n    for \(i = 1; i < NUM_WORDS; i\+\+\) begin : gen_rf.*?\n    end\n", re.S)
new_w = """    // Integer registers. Writes with the top address bit set address the FP file and are ignored here.
    // Port B has priority over port A, as in the flip-flop version.
    wire wa_ok = we_a_i & ~waddr_a_i[ADDR_WIDTH-1];
    wire wb_ok = we_b_i & ~waddr_b_i[ADDR_WIDTH-1];
    wire [ADDR_WIDTH-2:0] wa = waddr_a_i[ADDR_WIDTH-2:0];
    wire [ADDR_WIDTH-2:0] wb = waddr_b_i[ADDR_WIDTH-2:0];

    always_ff @(posedge clk) begin : bank_a_write
      if (wa_ok) bank_a[wa] <= wdata_a_i;
    end

    always_ff @(posedge clk) begin : bank_b_write
      if (wb_ok) bank_b[wb] <= wdata_b_i;
    end

    always_ff @(posedge clk) begin : lvt_write
      if (wa_ok) lvt[wa] <= 1'b0;
      if (wb_ok) lvt[wb] <= 1'b1;  // later assignment: port B wins on a same-register write
    end
"""
src, n3 = pat.subn(new_w, src)
print('replacements', n1, n2, n3, file=sys.stderr)
assert (n1, n2, n3) == (1, 3, 1), 'pattern not found; file differs from the expected structure'
open(sys.argv[2], 'w').write(src)
