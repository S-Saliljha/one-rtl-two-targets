// Proof harness for the SCR1 rewrite (R1a: unpacked array, reset removed). Same claim as above.
module miter (input clk, input rst_n, input [4:0] ra, rb, wa, input [31:0] da, input wea, output ok);
  wire [31:0] ga, gb, ha, hb; wire [1023:0] gd, hd;
  rf_gold g (.rst_n(rst_n), .clk(clk), .exu2mprf_rs1_addr_i(ra), .mprf2exu_rs1_data_o(ga), .exu2mprf_rs2_addr_i(rb),
    .mprf2exu_rs2_data_o(gb), .exu2mprf_w_req_i(wea), .exu2mprf_rd_addr_i(wa), .exu2mprf_rd_data_i(da), .dbg_o(gd));
  rf_gate h (.rst_n(rst_n), .clk(clk), .exu2mprf_rs1_addr_i(ra), .mprf2exu_rs1_data_o(ha), .exu2mprf_rs2_addr_i(rb),
    .mprf2exu_rs2_data_o(hb), .exu2mprf_w_req_i(wea), .exu2mprf_rd_addr_i(wa), .exu2mprf_rd_data_i(da), .dbg_o(hd));
  reg [31:0] written;
  always @(posedge clk) if (!rst_n) written <= 0; else if (wea) written <= written | (32'b1 << wa);
  function vis(input [4:0] a, input [31:0] w); vis = (a == 0) | w[a]; endfunction
  wire reads_ok = (!vis(ra, written) | ga == ha) & (!vis(rb, written) | gb == hb);
  reg state_ok; integer i;
  always @* begin state_ok = 1; for (i = 1; i < 32; i = i + 1) if (written[i] && gd[i*32+:32] != hd[i*32+:32]) state_ok = 0; end
  assign ok = !rst_n | (reads_ok & state_ok);
endmodule
