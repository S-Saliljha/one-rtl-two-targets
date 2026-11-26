// Proof harness for the CVE2 rewrite (RV32E=0, XInterface=1). Same claim as for CV32E40P.
module miter (input clk, input rst_ni, input [4:0] ra, rb, rc, wa, input [31:0] da, input wea, output ok);
  localparam NW = 0 ? 16 : 32;
  wire [31:0] ga, gb, gc, ha, hb, hc; wire [1023:0] gd, hd;
  rf_gold #(.RV32E(0), .XInterface(1)) g (.clk_i(clk), .rst_ni(rst_ni), .test_en_i(1'b0), .raddr_a_i(ra), .rdata_a_o(ga),
    .raddr_b_i(rb), .rdata_b_o(gb), .raddr_c_i(rc), .rdata_c_o(gc), .waddr_a_i(wa), .wdata_a_i(da), .we_a_i(wea), .dbg_o(gd));
  rf_gate #(.RV32E(0), .XInterface(1)) h (.clk_i(clk), .rst_ni(rst_ni), .test_en_i(1'b0), .raddr_a_i(ra), .rdata_a_o(ha),
    .raddr_b_i(rb), .rdata_b_o(hb), .raddr_c_i(rc), .rdata_c_o(hc), .waddr_a_i(wa), .wdata_a_i(da), .we_a_i(wea), .dbg_o(hd));
  reg [31:0] written;
  always @(posedge clk) if (!rst_ni) written <= 0; else if (wea) written <= written | (32'b1 << wa);
  function vis(input [4:0] a, input [31:0] w); vis = (a == 0) | (a >= NW) | w[a]; endfunction
  wire reads_ok = (!vis(ra, written) | ga == ha) & (!vis(rb, written) | gb == hb) & (!vis(rc, written) | gc == hc);
  reg state_ok; integer i;
  always @* begin state_ok = 1; for (i = 1; i < NW; i = i + 1) if (written[i] && gd[i*32+:32] != hd[i*32+:32]) state_ok = 0; end
  assign ok = !rst_ni | (reads_ok & state_ok);
endmodule
