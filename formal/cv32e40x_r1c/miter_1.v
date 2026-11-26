// Proof harness for the CV32E40X rewrite (general rule R1c), RV32=1 (1 = RV32E, 16 registers).
module miter (input clk, input rst_n, input [4:0] r0, r1, wa, input [31:0] da, input wea, output ok);
  localparam NW = 1 ? 16 : 32;
  wire [63:0] gr, hr; wire [1023:0] gd, hd;
  rf_gold #(.RV32(1)) g (.clk(clk), .rst_n(rst_n), .raddr_i({r1, r0}), .rdata_o(gr), .waddr_i(wa), .wdata_i(da), .we_i(wea), .dbg_o(gd));
  rf_gate #(.RV32(1)) h (.clk(clk), .rst_n(rst_n), .raddr_i({r1, r0}), .rdata_o(hr), .waddr_i(wa), .wdata_i(da), .we_i(wea), .dbg_o(hd));
  reg [31:0] written;
  always @(posedge clk) if (!rst_n) written <= 0; else if (wea && wa < NW) written <= written | (32'b1 << wa);
  // a read sees register (address mod NW), as in the original (the address is truncated for RV32E)
  function vis(input [4:0] a, input [31:0] w); vis = ((a % NW) == 0) | w[a % NW]; endfunction
  wire reads_ok = (!vis(r0, written) | gr[31:0] == hr[31:0]) & (!vis(r1, written) | gr[63:32] == hr[63:32]);
  reg state_ok; integer i;
  always @* begin state_ok = (gd[31:0] == 0); for (i = 1; i < 32; i = i + 1) if (written[i] && gd[i*32+:32] != hd[i*32+:32]) state_ok = 0; end
  assign ok = !rst_n | (reads_ok & state_ok);
endmodule
