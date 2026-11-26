// Proof harness for the Snitch rewrite (R1a, applied by the tool unchanged). Core configuration:
// 32 registers, 3 read ports, 1 write port, register 0 reads as zero. Same claim as for the other cores.
// The rewrite writes register 0 with zero on every clock edge (also during reset), so register 0 counts
// as written after the first clock edge.
module miter (input clk, input rst_n, input [4:0] r0, r1, r2, wa, input [31:0] da, input wea, output ok);
  wire [95:0] gr, hr; wire [1023:0] gd, hd;
  rf_gold #(.NrReadPorts(3), .AddrWidth(5), .ZeroRegZero(1), .NrWritePorts(1)) g (.clk_i(clk), .rst_ni(rst_n),
    .raddr_i({r2, r1, r0}), .rdata_o(gr), .waddr_i(wa), .wdata_i(da), .we_i(wea), .dbg_o(gd));
  rf_gate #(.NrReadPorts(3), .AddrWidth(5), .ZeroRegZero(1), .NrWritePorts(1)) h (.clk_i(clk), .rst_ni(rst_n),
    .raddr_i({r2, r1, r0}), .rdata_o(hr), .waddr_i(wa), .wdata_i(da), .we_i(wea), .dbg_o(hd));
  reg [31:0] written;
  always @(posedge clk) if (!rst_n) written <= 32'b1; else written <= written | 32'b1 | (wea ? (32'b1 << wa) : 32'b0);
  wire reads_ok = (!written[r0] | gr[31:0] == hr[31:0]) & (!written[r1] | gr[63:32] == hr[63:32]) & (!written[r2] | gr[95:64] == hr[95:64]);
  reg state_ok; integer i;
  always @* begin state_ok = 1; for (i = 0; i < 32; i = i + 1) if (written[i] && gd[i*32+:32] != hd[i*32+:32]) state_ok = 0; end
  assign ok = !rst_n | (reads_ok & state_ok);
endmodule
