// Proof harness: original (gold) and rewritten (gate) register files driven by the same inputs.
// "written" remembers which integer registers have been written since reset ended.
// Claim (ok): every written register holds the same value in both, and every read returns the same
// data unless it reads a register never written since reset (the original returns 0, the rewrite
// returns whatever the RAM held; RISC-V leaves register values after reset unspecified).
module miter (
  input clk, input rst_n,
  input [5:0] ra, rb, rc, wa, wb, input [31:0] da, db, input wea, web,
  output ok
);
  wire [31:0] ga, gb, gc, ha, hb, hc; wire [1023:0] gd, hd;
  rf_gold #(.ADDR_WIDTH(6)) g (.clk(clk), .rst_n(rst_n), .scan_cg_en_i(1'b0),
    .raddr_a_i(ra), .rdata_a_o(ga), .raddr_b_i(rb), .rdata_b_o(gb), .raddr_c_i(rc), .rdata_c_o(gc),
    .waddr_a_i(wa), .wdata_a_i(da), .we_a_i(wea), .waddr_b_i(wb), .wdata_b_i(db), .we_b_i(web), .dbg_o(gd));
  rf_gate #(.ADDR_WIDTH(6)) h (.clk(clk), .rst_n(rst_n), .scan_cg_en_i(1'b0),
    .raddr_a_i(ra), .rdata_a_o(ha), .raddr_b_i(rb), .rdata_b_o(hb), .raddr_c_i(rc), .rdata_c_o(hc),
    .waddr_a_i(wa), .wdata_a_i(da), .we_a_i(wea), .waddr_b_i(wb), .wdata_b_i(db), .we_b_i(web), .dbg_o(hd));
  reg [31:0] written;
  always @(posedge clk)
    if (!rst_n) written <= 32'b0;
    else written <= written | ((wea & ~wa[5]) ? (32'b1 << wa[4:0]) : 32'b0)
                            | ((web & ~wb[5]) ? (32'b1 << wb[4:0]) : 32'b0);
  function vis(input [5:0] a, input [31:0] w); vis = a[5] | (a[4:0] == 5'd0) | w[a[4:0]]; endfunction
  wire reads_ok = (!vis(ra, written) | ga == ha) & (!vis(rb, written) | gb == hb) & (!vis(rc, written) | gc == hc);
  reg state_ok; integer i;
  always @* begin state_ok = 1'b1; for (i = 0; i < 32; i = i + 1) if (written[i] && gd[i*32+:32] != hd[i*32+:32]) state_ok = 1'b0; end
  assign ok = !rst_n | (reads_ok & state_ok);
endmodule
